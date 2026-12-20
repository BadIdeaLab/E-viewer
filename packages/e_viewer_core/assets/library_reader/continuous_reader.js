import { SectionProgress } from '../foliate/progress.js'
import { ScrollChapter } from './scroll_chapter.js'
import { adjacent, windowIndices, visibleRange, anchorTop } from './scroll_position.js'

// One native scroll surface. Only the active section and its two neighbours
// own documents. No touch handler, scroll snap or timer drives scrollTop.
export class ContinuousReader {
    root = document.createElement('div')
    #chapters = new Map()
    #heights = new Map()
    #queue = Promise.resolve()
    #generation = 0
    #direction = 1
    #lastY = 0
    #frame
    #active
    #pending
    #position
    #failed = new Set()
    #resize
    #disposed = false
    #navigating = false

    constructor(view, handlers) {
        this.view = view
        this.handlers = handlers
        this.sections = view.book.sections
        this.progress = new SectionProgress(this.sections, 1500, 1600)
        this.root.id = 'reader-scroll'
        this.root.style.cssText = 'position:absolute;inset:0;overflow:auto;overflow-anchor:none;overscroll-behavior:contain'
        document.body.append(this.root)
        this.root.addEventListener('scroll', () => this.#schedule(), { passive: true })
        this.#resize = new ResizeObserver(() => {
            if (this.width !== this.root.clientWidth || this.height !== this.root.clientHeight)
                this.apply(this.settings)
        })
        this.#resize.observe(this.root)
    }

    #ordered() {
        return [...this.#chapters.values()].sort((a, b) => a.index - b.index)
    }

    #at(y) {
        const chapters = this.#ordered()
        return chapters.find(c => c.bottom > y) ?? chapters.at(-1)
    }

    #schedule() {
        if (this.#frame || this.#disposed || this.#navigating) return
        this.#frame = requestAnimationFrame(() => {
            this.#frame = null
            if (this.#navigating || this.#disposed) return
            const y = this.root.scrollTop
            this.#direction = Math.sign(y - this.#lastY) || this.#direction
            this.#lastY = y
            const current = this.#at(y + (this.#direction > 0 ? this.height - 1 : 0))
            if (current && current.index !== this.#active) {
                this.#active = current.index
                this.#preload(current.index)
            }
            this.report()
        })
    }

    #snapshot() {
        const y = this.root.scrollTop
        let chapter = this.#at(y + this.settings.marginBlock)
        if (!chapter) return
        const at = y + this.settings.marginBlock
        let range = visibleRange(chapter.doc, at - chapter.top)
        if (!range) {
            const next = this.#ordered().find(c => c.index > chapter.index && c.top < y + this.height)
            if (next) {
                chapter = next
                range = visibleRange(chapter.doc, 0)
            }
        }
        const local = y - chapter.top
        return { chapter, range, local, offset: anchorTop(range) - local }
    }

    report() {
        if (this.#disposed || this.#navigating) return
        const position = this.#snapshot()
        if (!position) return
        this.#position = position
        const { chapter, range, local } = position
        const { index, height } = chapter
        const last = this.#ordered().at(-1)
        const atEnd = adjacent(this.sections, last.index, 1) < 0 &&
            this.root.scrollTop + this.height >= last.bottom - 1
        const fraction = atEnd ? 1 : this.progress.getProgress(index, Math.max(0, local / height)).fraction
        const cfi = this.view.getCFI(index, range)
        this.handlers.relocate({ cfi, fraction, tocItem: this.view.getProgressOf(index, range).tocItem })
        return cfi
    }

    #setY(y) {
        if (Math.abs(this.root.scrollTop - y) > 0.5) this.root.scrollTop = y
        this.#lastY = this.root.scrollTop
    }

    apply(settings) {
        const old = this.#position
        this.settings = settings
        this.width = this.root.clientWidth
        this.height = this.root.clientHeight
        this.#heights.clear()
        for (const chapter of this.#chapters.values()) {
            chapter.style(this.handlers.css(settings), settings, this.height)
            chapter.measure(this.minHeight)
        }
        if (old && !old.chapter.closed && !this.#navigating) {
            const local = old.range ? anchorTop(old.range) - old.offset : old.local
            this.#setY(old.chapter.top + local)
            this.report()
        }
    }

    get minHeight() { return Math.ceil(this.height / 2) + 1 }

    #measure(chapter) {
        if (chapter.closed || this.#disposed) return
        const y = this.root.scrollTop
        const before = chapter.bottom <= y
        const height = chapter.height
        chapter.measure(this.minHeight)
        const delta = chapter.height - height
        if (!delta) return
        // Layout *below* the reader must never restore a stale CFI.
        const position = this.#position
        if (before) this.#setY(y + delta)
        else if (position?.chapter === chapter && position.range) {
            // Compare the same visible line before/after reflow. Preserve
            // any native scroll since the last sample, including momentum.
            const shift = anchorTop(position.range) - position.offset - position.local
            if (Math.abs(shift) > 0.5) {
                this.#setY(y + shift)
                position.local += shift
            }
        }
        this.#schedule()
    }

    // Serialize load/unload against foliate's shared blob cache. A newer
    // navigation invalidates queued work before it can alter the visible page.
    #enqueue(task) {
        const next = this.#queue.then(task)
        this.#queue = next.catch(() => {})
        return next
    }

    #evict(chapter) {
        const y = this.root.scrollTop
        const above = chapter.bottom <= y
        const height = chapter.height
        this.#heights.set(chapter.index, height)
        this.#chapters.delete(chapter.index)
        chapter.destroy()
        if (above) this.#setY(y - height)
    }

    async #load(index, generation) {
        if (generation !== this.#generation) return
        if (this.#chapters.has(index)) return this.#chapters.get(index)
        const chapter = new ScrollChapter(this.sections[index], index)
        this.#pending = chapter
        try {
            const next = this.#ordered().find(c => c.index > index)
            await chapter.load(this.root, next?.frame ?? null)
            if (generation !== this.#generation || chapter.closed) return
            if (chapter.vertical) {
                this.handlers.vertical(index, this.#active === index)
                return
            }
            const doc = chapter.doc
            doc.documentElement.lang ||= this.view.language.canonical ?? ''
            if (!this.view.language.isCJK) doc.documentElement.dir ||= this.view.language.direction ?? ''
            this.handlers.attach(doc)
            doc.addEventListener('click', event => {
                const link = event.target.closest?.('a[href]')
                if (!link) return
                event.preventDefault()
                const href = chapter.section.resolveHref(link.getAttribute('href'))
                if (!this.view.book.isExternal(href)) this.handlers.link(href)
            })
            chapter.style(this.handlers.css(this.settings), this.settings, this.height)
            const y = this.root.scrollTop
            chapter.measure(this.minHeight)
            this.#chapters.set(index, chapter)
            if (next && !this.#navigating) this.#setY(y + chapter.height)
            chapter.show(() => this.#measure(chapter))
            this.#failed.delete(index)
            return chapter
        } finally {
            if (!this.#chapters.has(index)) chapter.destroy()
            this.#pending = null
        }
    }

    #preload(index) {
        const generation = this.#generation
        const wanted = this.#window(index)
        this.#enqueue(async () => {
            for (const i of wanted) {
                if (generation !== this.#generation || index !== this.#active) return
                if (this.#chapters.has(i) || this.#failed.has(i)) continue
                if (this.#chapters.size === 3) {
                    const y = this.root.scrollTop
                    const victim = this.#ordered().find(c => !wanted.includes(c.index) &&
                        (c.bottom <= y || c.top >= y + this.height))
                    if (!victim) {
                        // Three short chapters are still visible. Recheck on
                        // the next scroll, as soon as one is fully offscreen.
                        this.#active = null
                        return
                    }
                    this.#evict(victim)
                }
                try {
                    await this.#load(i, generation)
                } catch (error) {
                    if (generation === this.#generation) this.#retry(i, error)
                }
            }
        }).catch(this.handlers.error)
    }

    #window(index) {
        const current = this.#chapters.get(index)
        // When returning to a known short section, load forwards first so
        // there's room to position its start even near the end of the book.
        const height = current?.height ?? this.#heights.get(index)
        return windowIndices(this.sections, index, height < this.height ? 1 : this.#direction)
    }

    #retry(index, error) {
        this.#failed.add(index)
        console.warn('EPUB section unavailable', index, error)
        const button = document.createElement('button')
        button.textContent = '↻ ' + (navigator.language.startsWith('zh') ? '重試載入章節' : 'Retry chapter')
        button.style.cssText = 'position:fixed;bottom:12px;left:50%;transform:translateX(-50%);z-index:1'
        button.onclick = () => {
            button.remove()
            this.#failed.delete(index)
            this.#preload(this.#active ?? this.#at(this.root.scrollTop).index)
        }
        this.root.append(button)
    }

    async goTo(target) {
        if (this.#disposed) return
        let resolved = this.view.resolveNavigation(target)
        if (target?.fraction <= 0) resolved = { index: adjacent(this.sections, -1, 1), anchor: 0 }
        if (target?.fraction >= 1) resolved = { index: adjacent(this.sections, this.sections.length, -1), anchor: 1 }
        if (!this.sections[resolved?.index]) {
            // Ignore an invalid link, but don't leave an empty reader when
            // the saved position belongs to an older edition of the book.
            if (this.#chapters.size) return
            resolved = { index: adjacent(this.sections, -1, 1) }
            if (resolved.index < 0) throw new Error('No readable EPUB sections')
        }
        const { index, anchor } = resolved
        const generation = ++this.#generation
        this.#pending?.destroy()
        this.#navigating = true
        this.#failed.clear()
        this.root.querySelectorAll('button').forEach(b => b.remove())
        return this.#enqueue(async () => {
            if (generation !== this.#generation) return
            try {
                const wanted = this.#window(index)
                for (const chapter of this.#ordered())
                    if (!wanted.includes(chapter.index)) this.#evict(chapter)
                this.#active = index
                const chapter = await this.#load(index, generation)
                if (!chapter || generation !== this.#generation) return
                for (const i of wanted.slice(1)) {
                    try { await this.#load(i, generation) }
                    catch (error) {
                        if (generation === this.#generation) this.#retry(i, error)
                    }
                    if (generation !== this.#generation) return
                }
                await chapter.doc.fonts.ready
                if (generation !== this.#generation) return
                for (const c of this.#chapters.values()) c.measure(this.minHeight)
                let location
                try { location = typeof anchor === 'function' ? anchor(chapter.doc) : anchor }
                catch { location = 0 }
                const offset = typeof location === 'number' ? chapter.height * location
                    : location ? anchorTop(location) - this.settings.marginBlock : 0
                this.#setY(chapter.top + Math.max(0, offset))
            } finally {
                if (generation === this.#generation) {
                    this.#navigating = false
                    this.report()
                    this.#schedule()
                }
            }
        })
    }

    move(direction) {
        this.root.scrollBy(0, direction * Math.max(1, this.height - this.settings.marginBlock * 2))
    }

    destroy() {
        this.#disposed = true
        this.#generation++
        this.#resize.disconnect()
        cancelAnimationFrame(this.#frame)
        this.#pending?.destroy()
        for (const chapter of this.#chapters.values()) chapter.destroy()
        this.#chapters.clear()
        this.root.remove()
        return this.#queue
    }
}
