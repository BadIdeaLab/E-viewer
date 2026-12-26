// Keep all positions relative to the section document. Never persist a
// scrollTop: it can change after reflow or explicit navigation.
export const adjacent = (sections, index, step) => {
    for (let i = index + step; i >= 0 && i < sections.length; i += step)
        if (sections[i].linear !== 'no') return i
    return -1
}

export const windowIndices = (sections, index, direction) =>
    [index, adjacent(sections, index, direction), adjacent(sections, index, -direction)]
        .filter(i => i >= 0)

// Slots are contiguous in reading order. Find an on-screen slot even when
// a fast fling has crossed several chapters that no longer have a document.
export const slotAt = (slots, y) => {
    let low = 0, high = slots.length - 1
    while (low < high) {
        const mid = (low + high) >> 1
        const slot = slots[mid]
        if (slot.offsetTop + slot.offsetHeight <= y) low = mid + 1
        else high = mid
    }
    return low
}

export const scrollWindow = (sections, visible, direction) => {
    const edge = direction > 0 ? visible.at(-1) : visible[0]
    const ahead = adjacent(sections, edge, direction)
    const wanted = [...visible]
    if (ahead >= 0) wanted.push(ahead)
    if (visible.length === 1) {
        const behind = adjacent(sections, edge, -direction)
        if (behind >= 0) wanted.push(behind)
    }
    return wanted
}

// A live neighbour already spans the visible boundary. Only grow the
// scroll surface beyond it while moving if we are close to running out.
export const canWaitAbove = (index, firstVisible, distance, height, measured) =>
    index < firstVisible && !measured && height > 0 && distance > height * 2

// Only sampled while an optional prepend is pending. An early scrollend
// or a slow frame alone must not turn a fling into an idle window.
export class ScrollRest {
    #since
    #y
    #frames = 0
    #elapsed = 0
    #contact = null

    get held() { return this.#contact !== null }
    readyAt(y) {
        return !this.held && this.#y === y && this.#frames >= 4 && this.#elapsed >= 120
    }

    touch(source, active) {
        if (!active && this.#contact !== source) return
        this.#contact = active ? source : null
        this.interrupt()
    }

    interrupt() {
        this.#frames = this.#elapsed = 0
        this.#since = undefined
    }

    sample(y, now) {
        if (this.held) return false
        if (this.#since == null || y !== this.#y) {
            this.interrupt()
            this.#since = now
            this.#y = y
        }
        this.#frames++
        this.#elapsed = now - this.#since
        return this.readyAt(y)
    }
}

const firstLine = (doc, node, y) => {
    const range = doc.createRange()
    range.selectNodeContents(node)
    const rects = range.getClientRects()
    if (!Array.from(rects).some(r => r.height && r.bottom > y)) return
    // Find the first character on this line, including when the paragraph
    // spans several screens. A collapsed range alone has no rect in WebKit.
    let low = 0, high = node.length
    while (low < high) {
        const mid = Math.floor((low + high) / 2)
        range.setStart(node, mid)
        range.setEnd(node, mid + 1)
        if (range.getBoundingClientRect().bottom <= y) low = mid + 1
        else high = mid
    }
    if (low === node.length) return
    range.setStart(node, low)
    range.collapse(true)
    return range
}

// Skip whole offscreen subtrees. No markers are inserted in the spine DOM:
// those would invalidate CFIs produced by the paginated reader.
export const visibleRange = (doc, y) => {
    const walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
        acceptNode(node) {
            if (node.nodeType === 3)
                return node.data.trim() ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_SKIP
            if (node.matches('script,style,template,head')) return NodeFilter.FILTER_REJECT
            const rect = node.getBoundingClientRect()
            if (rect.height && rect.bottom <= y) return NodeFilter.FILTER_REJECT
            if (rect.height && node.matches('img,svg,video')) return NodeFilter.FILTER_ACCEPT
            return NodeFilter.FILTER_SKIP
        },
    })
    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
        if (node.nodeType === 3) {
            const range = firstLine(doc, node, y)
            if (range) return range
        } else {
            const range = doc.createRange()
            range.setStart(node, 0)
            range.collapse(true)
            return range
        }
    }
}

export const anchorTop = anchor => {
    if (!anchor) return 0
    if (anchor.nodeType === 1) return anchor.getBoundingClientRect().top
    const node = anchor.startContainer
    if (!node) return 0
    if (node.nodeType === 1) return node.getBoundingClientRect().top
    const range = anchor.cloneRange()
    range.collapse(true)
    if (node.length > range.startOffset) range.setEnd(node, range.startOffset + 1)
    return range.getClientRects()[0]?.top ?? node.parentElement.getBoundingClientRect().top
}
