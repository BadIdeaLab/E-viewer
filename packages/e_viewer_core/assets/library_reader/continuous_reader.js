import { SectionProgress } from '../foliate/progress.js'
import { ScrollChapter } from './scroll_chapter.js'
import { adjacent, windowIndices, visibleRange, anchorTop, slotAt, scrollWindow, canWaitAbove, ScrollRest } from './scroll_position.js'

// One native scroll surface. Only the active section and its two neighbours
// own documents. No touch handler, scroll snap or timer drives scrollTop.
export class ContinuousReader {
    root = document.createElement('div')
    #chapters = new Map()
    #slots = []
    #measuredSpacers = new WeakSet()
    #tocSpacer
    #prepared
    #preloading = false
    #rest = new ScrollRest()
    #restFrame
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
        this.#watchContact(this.root)
        this.root.addEventListener('scroll', () => {
            this.#rest.interrupt()
            this.#schedule()
        }, { passive: true })
        this.#resize = new ResizeObserver(() => {
            if (this.width !== this.root.clientWidth || this.height !== this.root.clientHeight)
                this.apply(this.settings)
        })
        this.#resize.observe(this.root)
        handlers.trace?.connect(this.root, this.sections)
    }

    #ordered() {
        return [...this.#chapters.values()].sort((a, b) => a.index - b.index)
    }

    #slot(index) {
        let slot = this.#slots.find(s => +s.dataset.slot === index)
        if (slot) return slot
        slot = document.createElement('div')
        slot.dataset.slot = index
        // A hidden loading iframe must never add to a measured placeholder.
        slot.style.cssText = 'height:0;overflow:hidden'
        let at = this.#slots.findIndex(s => +s.dataset.slot > index)
        if (at < 0) at = this.#slots.length
        this.root.insertBefore(slot, this.#slots[at] ?? null)
        this.#slots.splice(at, 0, slot)
        return slot
    }

    #at(y) {
        const slot = this.#slots[slotAt(this.#slots, y)]
        return slot && this.#chapters.get(+slot.dataset.slot)
    }

    // WebKit can report a negative scrollTop during top-edge bounce. A new
    // slot above the first visible chapter still ends at logical Y = 0.
    // Normalize reads only; never write back just to stop overscroll.
    get #readingY() { return Math.max(0, this.root.scrollTop) }

    #watchContact(target) {
        const options = { capture: true, passive: true }
        const update = event => {
            if (this.#disposed) return
            this.#rest.touch(target, event.touches.length !== 0)
            if (this.#prepared) this.#checkRest()
        }
        for (const type of ['touchstart', 'touchend', 'touchcancel'])
            target.addEventListener(type, update, options)
    }

    #checkRest() {
        if (this.#restFrame != null || this.#rest.held || this.#disposed) return
        this.#restFrame = requestAnimationFrame(now => {
            this.#restFrame = null
            if (!this.#prepared || this.#navigating || this.#disposed || this.#rest.held) return
            if (this.#rest.sample(this.root.scrollTop, now)) this.#schedule()
            else this.#checkRest()
        })
    }

    #shouldWait(index) {
        const y = this.#readingY
        const first = this.#slots[slotAt(this.#slots, y)]
        if (!first || index >= +first.dataset.slot) return false
        const slot = this.#slots.find(s => +s.dataset.slot === index)
        const measured = !!slot?.offsetHeight && this.#measuredSpacers.has(slot)
        return canWaitAbove(index, +first.dataset.slot, y - first.offsetTop, this.height, measured)
            && !this.#rest.readyAt(this.root.scrollTop)
    }

    #wanted() {
        if (!this.#slots.length) return []
        const y = this.#readingY
        const first = slotAt(this.#slots, y)
        const last = slotAt(this.#slots, y + this.height - 0.01)
        const visible = this.#slots.slice(first, last + 1)
            .filter(s => s.offsetHeight > 0).map(s => +s.dataset.slot)
        this.handlers.trace?.window(visible, this.#direction)
        return visible.length ? scrollWindow(this.sections, visible, this.#direction) : []
    }

    #schedule() {
        if (this.#frame || this.#disposed || this.#navigating) return
        this.#frame = requestAnimationFrame(() => {
            this.#frame = null
            if (this.#navigating || this.#disposed) return
            const y = this.#readingY
            this.#direction = Math.sign(y - this.#lastY) || this.#direction
            this.#lastY = y
            this.report()
            this.#preload()
        })
    }

    #snapshot() {
        const y = this.#readingY
        let chapter = this.#at(y + this.settings.marginBlock)
        if (!chapter) return
        const at = y + this.settings.marginBlock
        let range = visibleRange(chapter.doc, at - chapter.top)
        if (!range) {
            const next = this.#at(chapter.bottom)
            if (next && next !== chapter && next.top < y + this.height) {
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
        this.handlers.trace?.visible(position)
        if (!position) return
        this.#position = position
        const { chapter, range, local } = position
        const { index, height } = chapter
        const last = this.#ordered().at(-1)
        const atEnd = adjacent(this.sections, last.index, 1) < 0 &&
            this.#readingY + this.height >= last.bottom - 1
        const fraction = atEnd ? 1 : this.progress.getProgress(index, Math.max(0, local / height)).fraction
        const cfi = this.view.getCFI(index, range)
        this.handlers.relocate({ cfi, fraction, tocItem: this.view.getProgressOf(index, range).tocItem })
        return cfi
    }

    #setY(y, source) {
        const raw = this.root.scrollTop
        const written = Math.abs(Math.max(0, raw) - y) > 0.5
        if (written) this.root.scrollTop = y
        const after = this.root.scrollTop
        this.#lastY = Math.max(0, after)
        this.handlers.trace?.write(source, raw, y, after, written)
    }

    // Save a section-relative anchor, not a DOM reference. A mode switch can
    // discard the original iframe while the settings sheet is still open.
    bookmark() {
        const cfi = this.report()
        const position = this.#position
        if (!cfi || !position) return
        const { chapter, range, offset } = position
        const media = range?.startContainer
        const height = media?.nodeType === 1 ? media.getBoundingClientRect().height : 0
        return { cfi, index: chapter.index, offset,
            ratio: height > 0 && offset < 0 ? -offset / height : null }
    }

    restore(bookmark) {
        const chapter = this.#chapters.get(bookmark?.index)
        if (!chapter || this.#navigating || this.#disposed) return
        const target = this.view.resolveNavigation(bookmark.cfi)
        if (typeof target?.anchor !== 'function') return
        const range = target.anchor(chapter.doc)
        if (!range) return
        const media = range.startContainer ?? range
        const height = media.nodeType === 1 ? media.getBoundingClientRect().height : 0
        const offset = bookmark.ratio != null && height > 0
            ? -height * bookmark.ratio : bookmark.offset
        this.#setY(chapter.top + anchorTop(range) - offset, 'restore')
        this.report()
    }

    // Paint live documents only. Future mounts use the same palette in attach().
    paint(settings, paintDocument) {
        this.settings = settings
        for (const chapter of this.#chapters.values()) paintDocument(chapter.doc)
    }

    apply(settings) {
        const old = this.#position
        this.settings = settings
        this.handlers.trace?.event(this.width == null ? 'layout' :
            this.width !== this.root.clientWidth || this.height !== this.root.clientHeight ? 'resize' : 'reflow')
        this.width = this.root.clientWidth
        this.height = this.root.clientHeight
        // A reflow invalidates detached measurements. Collapse the TOC reserve
        // before restoring the live anchor, even if its frame is still loading.
        this.#rest.interrupt()
        this.#measuredSpacers = new WeakSet()
        if (this.#tocSpacer) {
            this.handlers.trace?.event('invalid', +this.#tocSpacer.dataset.slot)
            this.#tocSpacer.style.height = '0'
            this.#tocSpacer = null
        }
        this.#schedule()
        for (const chapter of this.#chapters.values()) {
            chapter.style(this.handlers.css(settings), settings, this.height)
            chapter.measure(this.minHeight)
        }
        if (old && !old.chapter.closed && !this.#navigating) {
            const local = old.range ? anchorTop(old.range) - old.offset : old.local
            this.#setY(old.chapter.top + local, 'adjust')
            this.report()
        }
    }

    get minHeight() { return Math.ceil(this.height / 2) + 1 }

    #measure(chapter) {
        if (chapter.closed || this.#disposed) return
        const y = this.#readingY
        const before = chapter.bottom <= y
        const height = chapter.height
        chapter.measure(this.minHeight)
        const delta = chapter.height - height
        if (!delta) return
        // Layout *below* the reader must never restore a stale CFI.
        const position = this.#position
        this.handlers.trace?.event('remeasure', chapter.index, delta, before ? 1 : 0)
        if (before) this.#setY(y + delta, 'resizeAbove')
        else if (position?.chapter === chapter && position.range) {
            // Compare the same visible line before/after reflow. Preserve
            // any native scroll since the last sample, including momentum.
            const shift = anchorTop(position.range) - position.offset - position.local
            if (Math.abs(shift) > 0.5) {
                this.#setY(y + shift, 'resizeLine')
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
        this.#chapters.delete(chapter.index)
        this.#rest.touch(chapter.doc, false)
        this.handlers.trace?.untrack(chapter.doc)
        this.handlers.trace?.event('evict', chapter.index, this.#chapters.size)
        this.#measuredSpacers.add(chapter.slot)
        if (this.#position?.chapter === chapter) this.#position = null
        chapter.destroy()
    }

    #discardPrepared() {
        if (this.#prepared) this.handlers.trace?.event('discard', this.#prepared.index)
        cancelAnimationFrame(this.#restFrame)
        this.#restFrame = null
        this.#prepared?.destroy()
        this.#prepared = null
    }

    async #prepare(index, generation) {
        if (this.#prepared?.index === index) return this.#prepared
        this.#discardPrepared()
        const chapter = new ScrollChapter(this.sections[index], index)
        this.#pending = chapter
        try {
            this.handlers.trace?.event('prepare', index)
            await chapter.prepare()
            if (generation !== this.#generation || chapter.closed) return
            this.handlers.trace?.event('prepared', index)
            this.#prepared = chapter
            return chapter
        } finally {
            if (chapter !== this.#prepared) {
                this.handlers.trace?.event(generation !== this.#generation ? 'superseded' : 'discard', index)
                chapter.destroy()
            }
            this.#pending = null
        }
    }

    async #load(index, generation) {
        if (generation !== this.#generation) return
        if (this.#chapters.has(index)) return this.#chapters.get(index)
        const chapter = this.#prepared?.index === index
            ? this.#prepared : await this.#prepare(index, generation)
        if (!chapter || generation !== this.#generation) return
        this.#prepared = null
        this.#pending = chapter
        const slot = this.#slot(index)
        try {
            this.handlers.trace?.event('mount', index, this.#chapters.size + 1)
            await chapter.mount(slot)
            if (generation !== this.#generation || chapter.closed) return
            // A new gesture or reversal may have started while the hidden
            // frame loaded. Discard before measuring, not after moving the page.
            if (!this.#navigating && (!this.#wanted().includes(index) || this.#shouldWait(index))) {
                this.#schedule()
                return
            }
            if (chapter.vertical) {
                this.handlers.vertical(index, this.#navigating && this.#active === index)
                return
            }
            const doc = chapter.doc
            doc.documentElement.lang ||= this.view.language.canonical ?? ''
            if (!this.view.language.isCJK) doc.documentElement.dir ||= this.view.language.direction ?? ''
            this.#watchContact(doc)
            this.handlers.attach(doc)
            doc.addEventListener('click', event => {
                const link = event.target.closest?.('a[href]')
                if (!link) return
                event.preventDefault()
                const href = chapter.section.resolveHref(link.getAttribute('href'))
                if (!this.view.book.isExternal(href)) this.handlers.link(href)
            })
            chapter.style(this.handlers.css(this.settings), this.settings, this.height)
            const y = this.#readingY
            const reserved = chapter.height
            const above = chapter.bottom <= y && slot !== this.#slots.at(-1)
            chapter.measure(this.minHeight)
            this.#chapters.set(index, chapter)
            if (slot === this.#tocSpacer) this.#tocSpacer = null
            const delta = chapter.height - reserved
            this.handlers.trace?.event('measure', index, delta, reserved ? 1 : 0, above ? 1 : 0)
            if (above && delta && !this.#navigating) this.#setY(y + delta, 'insert')
            chapter.show(() => this.#measure(chapter))
            this.handlers.trace?.watch(chapter)
            this.handlers.trace?.event('show', index, this.#chapters.size)
            this.#failed.delete(index)
            return chapter
        } finally {
            if (!this.#chapters.has(index)) {
                chapter.destroy()
                if (!slot.offsetHeight && slot.isConnected) {
                    slot.remove()
                    this.#slots.splice(this.#slots.indexOf(slot), 1)
                }
            }
            this.#pending = null
        }
    }

    #preload() {
        if (this.#preloading) return
        const generation = this.#generation
        this.#preloading = true
        this.#enqueue(async () => {
            // Re-read the viewport after every await. Never queue a load per
            // scroll tick, or evict a visible document to satisfy an old plan.
            while (generation === this.#generation) {
                const wanted = this.#wanted()
                const index = wanted.find(i => !this.#chapters.has(i) && !this.#failed.has(i))
                if (index == null) {
                    this.#discardPrepared()
                    return
                }
                try {
                    if (index !== this.#prepared?.index)
                        this.handlers.trace?.event('want', index, this.#direction)
                    if (!await this.#prepare(index, generation)) return
                    const current = this.#wanted()
                    if (index !== current.find(i => !this.#chapters.has(i) && !this.#failed.has(i))) continue
                    if (this.#shouldWait(index)) {
                        this.#checkRest()
                        return
                    }
                    if (this.#chapters.size === 3) {
                        // If three short chapters are on screen, prepare the
                        // fourth resource but don't create a fourth iframe.
                        const live = current.slice(0, 3)
                        if (!live.includes(index)) return
                        const y = this.#readingY
                        const victim = this.#ordered().find(c => !live.includes(c.index) &&
                            (c.bottom <= y || c.top >= y + this.height))
                        if (!victim) return
                        this.#evict(victim)
                    }
                    const chapter = await this.#load(index, generation)
                    if (!chapter) return
                    this.report()
                } catch (error) {
                    if (generation === this.#generation) this.#retry(index, error)
                }
            }
        }).catch(this.handlers.error).finally(() => {
            this.#preloading = false
        })
    }

    #retry(index, error) {
        this.handlers.trace?.event('failed', index)
        this.#failed.add(index)
        if (this.#tocSpacer && +this.#tocSpacer.dataset.slot === index)
            this.#measuredSpacers.delete(this.#tocSpacer)
        console.warn('EPUB section unavailable', index, error)
        const button = document.createElement('button')
        button.textContent = '↻ ' + (navigator.language.startsWith('zh') ? '重試載入章節' : 'Retry chapter')
        button.style.cssText = 'position:fixed;bottom:12px;left:50%;transform:translateX(-50%);z-index:1'
        button.onclick = () => {
            this.handlers.trace?.event('retry', index)
            button.remove()
            this.#failed.delete(index)
            this.#schedule()
        }
        this.root.append(button)
    }

    // Keep only the next spacer needed on a reverse crossing. A missing
    // neighbour is a gap, not evidence of where the earlier section belongs.
    #reverseSpacer(index) {
        const previous = adjacent(this.sections, index, -1)
        if (!this.#chapters.has(previous)) {
            this.handlers.trace?.event('missingPrev')
            return
        }
        const earlier = adjacent(this.sections, previous, -1)
        const slot = this.#slots.find(s => +s.dataset.slot === earlier)
        if (!slot || !this.#measuredSpacers.has(slot) || !slot.offsetHeight) {
            this.handlers.trace?.event(earlier < 0 ? 'noEarlier' : slot ? 'staleSlot' : 'absent')
            return
        }
        return slot
    }

    async goTo(target, { fromToc = false } = {}) {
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
        const nav = this.handlers.trace?.navigate(index, target, fromToc)
        this.#pending?.destroy()
        this.#discardPrepared()
        this.#rest = new ScrollRest()
        this.#navigating = true
        this.#failed.clear()
        this.root.querySelectorAll('button').forEach(b => b.remove())
        return this.#enqueue(async () => {
            if (generation !== this.#generation) {
                this.handlers.trace?.event('stale', index, nav)
                return
            }
            try {
                const wanted = windowIndices(this.sections, index, 1)
                for (const chapter of this.#ordered())
                    if (!wanted.includes(chapter.index)) this.#evict(chapter)
                this.#tocSpacer = fromToc ? this.#reverseSpacer(index) : null
                this.handlers.trace?.event(this.#tocSpacer ? 'reserved' : 'noReserve', index)
                this.#slots = this.#slots.filter(slot => {
                    if (slot === this.#tocSpacer || this.#chapters.has(+slot.dataset.slot)) return true
                    slot.remove()
                    return false
                })
                this.#direction = 1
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
                this.#setY(chapter.top + Math.max(0, offset), 'position')
                this.handlers.trace?.event('land', index)
            } finally {
                if (generation !== this.#generation) this.handlers.trace?.event('stale', index, nav)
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
        this.handlers.trace?.disconnect()
        this.#resize.disconnect()
        cancelAnimationFrame(this.#frame)
        this.#pending?.destroy()
        this.#discardPrepared()
        this.#tocSpacer = null
        this.#slots.length = 0
        for (const chapter of this.#chapters.values()) chapter.destroy()
        this.#chapters.clear()
        this.root.remove()
        return this.#queue
    }
}
