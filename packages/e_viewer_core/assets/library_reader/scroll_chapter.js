// One spine document per frame, but only the host scrolls. Keep the document
// intrinsic height independent of the iframe's changing viewport height.
export class ScrollChapter {
    frame = document.createElement('iframe')
    #observer
    #style
    #cancel
    #loaded = false

    constructor(section, index) {
        this.section = section
        this.index = index
        this.frame.dataset.section = index
        this.frame.setAttribute('sandbox', 'allow-same-origin allow-scripts')
        this.frame.setAttribute('scrolling', 'no')
        this.frame.style.cssText = 'display:block;border:0;width:100%;height:0;overflow:hidden;visibility:hidden'
    }

    get doc() { return this.frame.contentDocument }
    get top() { return this.frame.offsetTop }
    get height() { return this.frame.offsetHeight }
    get bottom() { return this.top + this.height }

    async load(parent, before) {
        const url = await this.section.load()
        if (!url) throw new Error('Empty EPUB section')
        this.#loaded = true
        if (this.closed) return this.destroy()
        await new Promise((resolve, reject) => {
            const timer = setTimeout(() => finish(new Error('Section timed out')), 15000)
            const finish = error => {
                clearTimeout(timer)
                this.frame.onload = this.frame.onerror = this.#cancel = null
                if (error) reject(error)
                else resolve()
            }
            this.#cancel = () => finish()
            this.frame.onload = () => finish()
            this.frame.onerror = () => finish(new Error('Section load failed'))
            this.frame.src = url
            parent.insertBefore(this.frame, before)
        })
        if (this.closed) return
        const doc = this.doc
        if (!doc?.body || !doc.head) throw new Error('Invalid EPUB section')
        this.vertical = /^(vertical|sideways)/.test(doc.defaultView.getComputedStyle(doc.body).writingMode)
        this.#style = doc.createElementNS('http://www.w3.org/1999/xhtml', 'style')
        doc.head.append(this.#style)
    }

    style(css, settings, viewportHeight) {
        const { marginInline, marginBlock } = settings
        const mediaHeight = Math.max(1, viewportHeight - marginBlock * 2)
        this.#style.textContent = css + `
            html, body {
                height: auto !important; min-height: 0 !important; margin: 0 !important;
                box-sizing: border-box !important; overflow: hidden !important;
            }
            html { padding: ${marginBlock}px ${marginInline}% !important; }
            body { display: flow-root !important; }
            img, svg, video { max-height: ${mediaHeight}px !important; object-fit: contain !important; }
        `
    }

    measure(minHeight) {
        // Three tiny sections must not all fit in the viewport and strand
        // the reader. Space the sections, not the scrolling surface.
        const height = Math.max(minHeight, Math.ceil(this.doc.documentElement.getBoundingClientRect().height))
        if (height !== this.height) this.frame.style.height = height + 'px'
    }

    show(onResize) {
        this.frame.style.visibility = 'visible'
        this.#observer = new ResizeObserver(onResize)
        this.#observer.observe(this.doc.documentElement)
    }

    destroy() {
        this.closed = true
        this.#cancel?.()
        this.#observer?.disconnect()
        this.frame.remove()
        if (this.#loaded) {
            this.#loaded = false
            this.section.unload?.()
        }
    }
}
