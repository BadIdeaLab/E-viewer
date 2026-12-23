// Reader-owned attributes only: inserting wrappers would invalidate EPUB CFIs.
const excluded = 'nav, header, footer, aside, h1, h2, h3, h4, h5, h6, figure, figcaption, ' +
    'pre, code, samp, kbd, table, ol, ul, dl, li, blockquote, ruby, rt, rp, svg, math, ' +
    'img, picture, video, audio, canvas, [role="heading"], [role="doc-toc"], [role="doc-footnote"]'
const nonProse = /(?:^|[\s._:-])(?:poem|poetry|stanza|verse|lyrics|caption|code|figure|image|illustration|toc|title|subtitle|heading|footnote|endnote|notes?|dedication|epigraph|pagebreak|colophon|copyright)(?:$|[\s._:\d-])/i

const isProse = p => {
    if (!p.textContent.trim() || p.closest(excluded) || p.querySelector(excluded)) return false
    for (let node = p; node && node !== p.ownerDocument.documentElement; node = node.parentElement) {
        if (nonProse.test([node.getAttribute('class'), node.id, node.getAttribute('epub:type')].join(' ')))
            return false
    }
    return true
}

export function markProse(doc) {
    for (const p of doc.querySelectorAll('p')) {
        p.removeAttribute('data-reader-prose')
        p.removeAttribute('data-reader-next')
        p.removeAttribute('data-reader-previous')
        if (!isProse(p)) continue
        p.dataset.readerProse = ''
        const prev = p.previousElementSibling
        if (!prev?.hasAttribute('data-reader-prose')) continue
        // Whitespace and comments do not separate a run of prose.
        let node = p.previousSibling
        while (node && node !== prev && (node.nodeType === 8 ||
            (node.nodeType === 3 && !node.textContent.trim()))) node = node.previousSibling
        if (node !== prev) continue
        prev.dataset.readerNext = ''
        p.dataset.readerPrevious = ''
    }
}

const fonts = new Map([
    ['system', 'system-ui, sans-serif'],
    ['serif', 'serif'],
    ['sans', 'sans-serif'],
    ['mono', 'monospace'],
])
const valid = (n, min, max) => Number.isFinite(n) && n >= min && n <= max
const rgb = (value, fallback) => typeof value === 'string' && /^#[\da-f]{6}$/i.test(value) ? value : fallback

// The WebView bridge receives complete, validated profiles from Flutter.
// The public JS surface also accepts partial changes during reader setup.
export const normalizeStyle = s => ({
    flow: s.flow === 'scrolled' ? 'scrolled' : 'paginated',
    animated: s.animated !== false,
    marginInline: valid(s.marginInline, 0, 25) ? s.marginInline : 6,
    marginBlock: valid(s.marginBlock, 0, 120) ? s.marginBlock : 40,
    fontSize: valid(s.fontSize, 60, 220) ? s.fontSize : 100,
    lineHeight: valid(s.lineHeight, 1, 2.6) ? s.lineHeight : 1.6,
    paragraphSpacing: valid(s.paragraphSpacing, 0, 2) ? s.paragraphSpacing : null,
    letterSpacing: valid(s.letterSpacing, 0, 0.30) ? s.letterSpacing : null,
    textIndent: valid(s.textIndent, 0, 3) ? s.textIndent : null,
    fontFamily: fonts.has(s.fontFamily) ? s.fontFamily : 'original',
    bold: s.bold === true,
    justify: typeof s.justify === 'boolean' ? s.justify : null,
    foreground: rgb(s.foreground, '#1c1c1e'),
    background: rgb(s.background, '#ffffff'),
})

// Both inputs are normalized. Adding a new layout property must opt into
// the cheap path explicitly if (and only if) it never affects geometry.
export const needsReflow = (current, next) => Object.keys(next).some(key =>
    key !== 'background' && key !== 'foreground' && key !== 'animated' && current[key] !== next[key])

export function proseCSS(s) {
    const rules = []
    const font = fonts.get(s.fontFamily)
    if (font) rules.push('font-family: ' + font + ' !important;')
    if (s.bold) rules.push('font-weight: bold !important;')
    if (s.letterSpacing != null) rules.push('letter-spacing: ' + s.letterSpacing + 'em !important;')
    if (s.textIndent != null) rules.push('text-indent: ' + s.textIndent + 'em !important;')
    if (s.justify != null) rules.push('text-align: ' + (s.justify ? 'justify' : 'start') + ' !important;')
    const paragraph = 'body p[data-reader-prose]'
    const css = rules.length ? [paragraph + ' { ' + rules.join(' ') + ' }'] : []
    if (s.paragraphSpacing != null) {
        css.push(paragraph + '[data-reader-next] { margin-block-end: 0 !important; }',
            paragraph + '[data-reader-previous] { margin-block-start: ' + s.paragraphSpacing + 'em !important; }')
    }
    return css.join('\n')
}
