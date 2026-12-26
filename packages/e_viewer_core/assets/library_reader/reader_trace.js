// Single-use, local-only trace. No book, URL, CFI, raw position or touch
// coordinate crosses the boundary. The host validates this schema again.
import { adjacent, anchorTop } from './scroll_position.js'

const lifetime = 60000
const bound = n => Number.isFinite(n) ? Math.max(-10000000, Math.min(10000000, Math.round(n))) : 0

// Tuple layout: ms, event, gesture, navigation, relative section, a, b, c.
// Only an explicit stop can return the buffer; expiry never posts to Dart.
export class TraceBuffer {
    #rows = []
    #start
    #clock
    #dropped = 0
    #opening = []
    #cut
    #frozen
    #timer
    #finished = false

    constructor(clock = () => performance.now(), onExpire = () => {}) {
        this.#clock = clock
        this.#start = clock()
        this.#timer = setTimeout(() => {
            this.freeze()
            onExpire()
        }, lifetime)
    }

    get active() { return !this.#finished && !this.#frozen }

    #trim(now) {
        while (this.#rows.length && (this.#rows[0][0] < now - 10000 || this.#rows.length > 512)) {
            this.#rows.shift()
            this.#dropped++
        }
    }

    add(kind, phase, nav, relative = 9, a = 0, b = 0, c = 0) {
        if (!this.active) return
        const ms = Math.round(this.#clock() - this.#start)
        if (ms > lifetime) return
        const row = [ms, kind, phase, nav, relative, bound(a), bound(b), bound(c)]
        if (nav <= 1 && this.#opening.length < 24) this.#opening.push(row)
        this.#rows.push(row)
        this.#trim(ms)
    }

    // Snapshot before the menu gesture. Invalidate if reading continues.
    mark() {
        if (this.active) this.#cut = this.#snapshot()
    }

    resume() { this.#cut = null }

    #snapshot() {
        const elapsed = Math.min(lifetime, Math.round(this.#clock() - this.#start))
        this.#trim(elapsed)
        return { elapsed, dropped: this.#dropped, opening: [...this.#opening], rows: [...this.#rows] }
    }

    freeze() {
        if (!this.active) return
        clearTimeout(this.#timer)
        this.#frozen = this.#cut ?? this.#snapshot()
        this.#cut = null
        this.#opening = []
        this.#rows = []
    }

    take() {
        if (this.#finished) return
        this.freeze()
        const summary = this.#frozen
        this.clear()
        return summary
    }

    clear() {
        clearTimeout(this.#timer)
        this.#finished = true
        this.#rows = []
        this.#opening = []
        this.#cut = this.#frozen = null
    }
}

// Geometry is sampled once per frame near changes. There is never a write to
// the scrolling element or a blocking touch handler in this observer.
export class ReaderTrace {
    #buffer = new TraceBuffer(undefined, () => this.disconnect())
    #nav = 0
    #phase = 'unknown'
    #center
    #previousToc
    #root
    #sections
    #listeners
    #touchDoc
    #moving = false
    #watching = new WeakMap()
    #y
    #anchor
    #candidate
    #visible
    #window
    #raf
    #idle = 0
    #sequence = 0
    #checks = []
    #initial

    constructor(resuming) {
        this.#initial = resuming ? 'resume' : 'open'
        this.event(this.#initial)
    }

    connect(root, sections) {
        if (!this.#buffer.active) return
        this.disconnect()
        this.#root = root
        this.#sections = sections
        this.#listeners = new AbortController()
        const options = { passive: true, signal: this.#listeners.signal }
        root.addEventListener('scroll', () => {
            this.#buffer.resume()
            this.#idle = 0
            this.#sample()
        }, options)
        root.addEventListener('scrollend', () => {
            if (!this.#touchDoc) this.#phase = 'still'
            this.event('scrollEnd')
        }, options)
        this.event('continuous')
    }

    #relative(index) {
        const sections = this.#sections
        if (index == null || index < 0 || this.#center == null || !sections) return 9
        if (index === this.#center) return 0
        const step = Math.sign(index - this.#center)
        const first = adjacent(sections, this.#center, step)
        if (first === index) return step
        return first >= 0 && adjacent(sections, first, step) === index ? 2 * step : 9
    }

    event(kind, index, a, b, c) {
        if (!this.#buffer.active) return
        this.#buffer.add(kind, this.#phase, this.#nav, this.#relative(index), a, b, c)
    }

    navigate(index, target, fromToc) {
        if (!this.#buffer.active) return
        this.#buffer.resume()
        this.#nav++
        let kind = this.#nav === 1 ? this.#initial : 'link'
        if (fromToc) {
            kind = !this.#previousToc ? 'toc' :
                this.#previousToc.target === target ? 'repeat' :
                this.#previousToc.index === index ? 'fragment' : 'another'
            // Used only for equality inside this reader. Never copied to a row.
            this.#previousToc = { target, index }
        } else if (target?.fraction != null) kind = 'fraction'
        this.event(kind, index)
        this.#center = index
        this.#anchor = this.#candidate = this.#visible = null
        this.#y = undefined
        return this.#nav
    }

    // Listeners belong to each chapter document, not the long-lived surface.
    // A removed document must not look like a successful finger release.
    watch(chapter) {
        if (!this.#buffer.active) return
        const doc = chapter.doc
        this.#watching.set(doc, this.#nav)
        let y
        let direction
        const on = (type, listener) => doc.addEventListener(type, event => {
            if (this.#buffer.active && this.#root && this.#watching.has(doc)) listener(event)
        }, { capture: true, passive: true })
        on('touchstart', e => {
            this.#buffer.mark()
            this.#touchDoc = doc
            y = e.touches[0]?.clientY
            direction = 0
            this.#moving = false
            this.#phase = 'held'
            this.event('down', chapter.index)
        })
        on('touchmove', e => {
            const current = e.touches[0]?.clientY
            if (this.#touchDoc !== doc || current == null || y == null) return
            const sign = Math.sign(current - y)
            y = current
            if (!sign || sign === direction) return
            direction = sign
            this.#moving = true
            this.#buffer.resume()
            this.event('move', chapter.index, sign)
        })
        on('touchend', e => {
            if (e.touches.length || this.#touchDoc !== doc) return
            this.#touchDoc = null
            this.#phase = 'released'
            this.event('up', chapter.index)
            this.#idle = 0
            this.#sample()
        })
        on('touchcancel', () => this.untrack(doc))
    }

    untrack(doc) {
        if (this.#touchDoc !== doc) return
        this.#touchDoc = null
        this.#phase = 'unknown'
        this.#buffer.resume()
        this.event('cancel')
    }

    menu() {
        if (this.#moving) this.#buffer.mark()
    }

    window(indices, direction) {
        if (!this.#buffer.active) return
        const first = this.#relative(indices[0])
        const last = this.#relative(indices.at(-1))
        const key = [first, last, direction, indices.length].join(':')
        if (key === this.#window) return
        this.#window = key
        this.event('window', null, first, last, direction)
    }

    visible(position) {
        if (!this.#buffer.active) return
        if (!position) {
            this.event('gap')
            this.#candidate = null
        } else {
            const { chapter, range } = position
            if (this.#visible !== chapter.index) {
                this.event(this.#visible == null ? 'visible' : 'cross', chapter.index)
                this.#visible = this.#center = chapter.index
            }
            this.#candidate = range ? { chapter, range } : null
        }
        this.#sample()
    }

    write(source, raw, target, after, written) {
        if (!this.#buffer.active) return
        const y = Math.max(0, raw)
        const id = ++this.#sequence
        this.event(source, null, id, target - y, raw < 0 ? 1 : 0)
        this.event(written ? 'write' : 'skip', null, id, Math.max(0, after) - y, after < 0 ? 1 : 0)
        if (written) {
            this.#checks.push({ id, y, frame: 0 })
            this.#sample()
        }
    }

    #point({ chapter, range }) {
        if (chapter.closed || !range.startContainer?.isConnected) return
        const outer = chapter.frame.getBoundingClientRect()
        const inner = anchorTop(range)
        const top = outer.top + inner
        const surface = this.#root.getBoundingClientRect()
        // A tall illustration can start above the viewport and remain visible.
        const node = range.startContainer
        const extent = node.nodeType === 1 ? node.getBoundingClientRect().height : 1
        if (top >= surface.bottom || top + extent <= surface.top) return
        return { inner, top: top - surface.top, media: node.nodeType === 1 }
    }

    #sample() {
        if (this.#raf || !this.#root || !this.#buffer.active) return
        this.#raf = requestAnimationFrame(() => {
            this.#raf = null
            if (!this.#buffer.active) return
            try {
                this.#observe()
            } catch {
                // A chapter can disappear between an event and this frame.
                this.event('lost')
                this.#anchor = this.#candidate = null
            }
            if (this.#checks.length || (this.#phase === 'released' && this.#idle < 4)) this.#sample()
        })
    }

    #observe() {
        const raw = this.#root.scrollTop
        const y = Math.max(0, raw)
        const dy = y - (this.#y ?? y)
        this.#y = y
        if (dy || raw < 0) this.event('scroll', null, dy, raw < 0 ? 1 : 0)
        for (const check of this.#checks) {
            this.event(++check.frame === 1 ? 'read1' : 'read2', null,
                check.id, y - check.y, raw < 0 ? 1 : 0)
        }
        this.#checks = this.#checks.filter(check => check.frame < 2)
        if (this.#anchor) {
            const point = this.#point(this.#anchor)
            if (!point) {
                this.event('lost')
                this.#anchor = null
            } else {
                const delta = point.top - this.#anchor.top
                const inner = point.inner - this.#anchor.inner
                if (delta || inner || dy) this.event(point.media ? 'image' : 'line',
                    this.#anchor.chapter.index, delta, inner, dy)
                Object.assign(this.#anchor, point)
            }
        }
        if (!this.#anchor && this.#candidate) {
            const point = this.#point(this.#candidate)
            if (point) {
                this.#anchor = { ...this.#candidate, ...point }
                this.event(point.media ? 'imageStart' : 'lineStart', this.#anchor.chapter.index)
            }
        }
        this.#idle = dy ? 0 : this.#idle + 1
        if (this.#idle === 4 && this.#phase === 'released') this.event('quiet')
    }

    disconnect() {
        this.#watching = new WeakMap()
        this.#listeners?.abort()
        if (this.#raf) cancelAnimationFrame(this.#raf)
        this.#raf = null
        this.#root = this.#sections = this.#touchDoc = this.#previousToc = null
        this.#candidate = this.#anchor = this.#visible = this.#center = null
        this.#phase = 'unknown'
        this.#checks = []
    }

    take() {
        this.disconnect()
        return this.#buffer.take()
    }

    clear() {
        this.disconnect()
        this.#buffer.clear()
    }
}
