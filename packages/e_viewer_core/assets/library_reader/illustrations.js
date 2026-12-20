// Restrict the layout adaptation to a single image wrapped in plain containers.
// Do not infer "image-only" from innerText: hidden text, captions and SVG text
// still belong to the book and must not be discarded or clipped.
export const markSingleImageDocument = doc => {
    const wrappers = []
    let element = doc.body
    const containers = new Set(['body', 'div', 'p', 'span', 'a', 'section', 'figure'])
    while (element && containers.has(element.localName)) {
        const children = [...element.childNodes].filter(node =>
            node.nodeType !== 8 && !(node.nodeType === 3 && !node.textContent.trim()) &&
            !(node.nodeType === 1 && ['script', 'style', 'link', 'meta'].includes(node.localName)))
        if (children.length !== 1 || children[0].nodeType !== 1) return false
        wrappers.push(element)
        element = children[0]
    }
    if (element?.localName !== 'img') return false
    for (const wrapper of wrappers) wrapper.setAttribute('data-reader-image-wrapper', '')
    element.setAttribute('data-reader-single-image', '')
    return true
}

// The paginator's iframe height already excludes its header/footer margins.
// Leave one pixel of rounding slack; never hide overflow to conceal extra pages.
// Styles are absent in scrolled mode, so the publisher's layout returns intact.
export const singleImageCSS = flow => flow !== 'paginated' ? '' : `
    [data-reader-image-wrapper] {
        display: flex !important;
        align-items: center !important;
        justify-content: center !important;
        box-sizing: border-box !important;
        width: 100% !important;
        height: 100% !important;
        min-width: 0 !important;
        min-height: 0 !important;
        margin: 0 !important;
        padding: 0 !important;
        border: 0 !important;
        break-before: auto !important;
        break-after: auto !important;
        -webkit-column-break-before: auto !important;
        -webkit-column-break-after: auto !important;
    }
    body[data-reader-image-wrapper] { height: calc(100vh - 1px) !important; }
    img[data-reader-single-image] {
        display: block !important;
        width: 100% !important;
        height: 100% !important;
        object-fit: contain !important;
        margin: 0 !important;
        padding: 0 !important;
        break-before: auto !important;
        break-after: auto !important;
        -webkit-column-break-before: auto !important;
        -webkit-column-break-after: auto !important;
    }
`

const positionOffset = (value, space) => {
    if (value.endsWith('%')) return space * parseFloat(value) / 100
    if (value.endsWith('px')) return parseFloat(value)
    return NaN
}

// The click and bounding rect are both local to the chapter viewport.
// A contain image can fill its element without painting all of it.
export const isImageGap = (image, { clientX, clientY, detail }) => {
    if (image.localName !== 'img' || (!detail && !clientX && !clientY)) return false
    const { naturalWidth, naturalHeight } = image
    if (!naturalWidth || !naturalHeight) return false
    const style = image.ownerDocument.defaultView.getComputedStyle(image)
    if (style.objectFit !== 'contain' || (style.transform && style.transform !== 'none')) return false
    const position = style.objectPosition.split(/\s+/)
    if (position.length !== 2) return false

    const rect = image.getBoundingClientRect()
    const inset = side => (parseFloat(style['border' + side + 'Width']) || 0)
        + (parseFloat(style['padding' + side]) || 0)
    const left = inset('Left'), top = inset('Top')
    const width = rect.width - left - inset('Right')
    const height = rect.height - top - inset('Bottom')
    if (width <= 0 || height <= 0) return false

    const scale = Math.min(width / naturalWidth, height / naturalHeight)
    const w = naturalWidth * scale, h = naturalHeight * scale
    const x = clientX - rect.left - left - positionOffset(position[0], width - w)
    const y = clientY - rect.top - top - positionOffset(position[1], height - h)
    if (!Number.isFinite(x) || !Number.isFinite(y)) return false
    return x < 0 || y < 0 || x >= w || y >= h
}
