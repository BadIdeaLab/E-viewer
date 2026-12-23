import assert from 'node:assert/strict'
import { setTimeout as delay } from 'node:timers/promises'

// Use a separate hidden chapter frame to cover exceptional content without
// changing the structural paths of the two chapters used for CFI checks.
async function checkProseBoundary() {
    const { markProse, normalizeStyle, proseCSS } = await import(new URL('./reader_style.js', location.href))
    const frame = document.createElement('iframe')
    frame.style.cssText = 'position:absolute;top:0;left:0;width:500px;height:500px;visibility:hidden'
    const loaded = new Promise(resolve => { frame.onload = resolve })
    // A blob created by this origin has the same sandbox access as a spine.
    const html = `<!DOCTYPE html><body>
        <nav><p>Contents</p></nav><h2>Heading</h2><p class="poem">Verse</p>
        <figure><figcaption><p>Note</p></figcaption></figure>
        <ol><li><p>Item</p></li></ol><table><tr><td><p>Cell</p></td></tr></table>
        <p>Example <code>abc</code></p><p><ruby>字<rt>zi</rt></ruby></p>
        <div dir="rtl"><p>ألف</p><p>باء</p></div>
        <div style="writing-mode:vertical-rl;height:220px"><p>縱書第一段</p><p>縱書第二段</p></div>
        <div><p>First<br>line</p><img alt="plate"><p>Second</p></div>
    </body>`
    const url = URL.createObjectURL(new Blob([html], { type: 'text/html' }))
    frame.src = url
    document.body.append(frame)
    try {
        await loaded
        const doc = frame.contentDocument
        markProse(doc)
        const style = doc.createElement('style')
        style.textContent = proseCSS(normalizeStyle({
            paragraphSpacing: 2, letterSpacing: 0.3, textIndent: 3, justify: false,
        }))
        doc.head.append(style)
        const rules = node => doc.defaultView.getComputedStyle(node)
        const paragraphs = [...doc.querySelectorAll('p[data-reader-prose]')]
        const [rtl, rtlNext, vertical, verticalNext] = paragraphs
        return {
            marked: paragraphs.length,
            adjacent: doc.querySelectorAll('[data-reader-previous]').length,
            excluded: doc.querySelectorAll('nav [data-reader-prose], figure [data-reader-prose], table [data-reader-prose], li [data-reader-prose], .poem[data-reader-prose]').length,
            rtl: [rules(rtl).textAlign, rules(rtl).direction, rules(rtlNext).marginTop],
            vertical: [rules(vertical).marginLeft, rules(verticalNext).marginRight, rules(vertical).letterSpacing],
        }
    } finally {
        frame.remove()
        URL.revokeObjectURL(url)
    }
}

// Measure the actual chapter frames. A CSS-only repaint must not be a
// reflow that happens to land at the same position.
async function checkPaint() {
    const { ContinuousReader } = await import(new URL('./continuous_reader.js', location.href))
    const root = document.querySelector('#reader-scroll')
    const view = document.querySelector('foliate-view')
    const renderer = view.renderer
    const docs = () => root
        ? [...root.querySelectorAll('iframe')].map(f => f.contentDocument)
        : renderer.getContents().map(c => c.doc)
    const initial = docs()
    const positions = () => initial.map(doc => {
        const p = doc.querySelectorAll('p')[12]
        const range = doc.createRange()
        range.selectNodeContents(p)
        return [root?.scrollTop, renderer.page, doc.documentElement.scrollHeight,
            ...Array.from(range.getClientRects(), r => [r.x, r.y, r.width, r.height])]
    })
    const before = JSON.stringify(positions())
    const moves = () => window.__readerMessages.filter(m => m.type === 'relocate').length
    const reports = moves()
    const calls = []
    const restore = []
    const track = (object, key) => {
        const original = object[key]
        object[key] = function(...args) {
            calls.push(key)
            return original.apply(this, args)
        }
        restore.push(() => { object[key] = original })
    }
    const paint = () => docs().map(doc => {
        const css = doc.defaultView.getComputedStyle(doc.documentElement)
        return [css.color, css.backgroundColor]
    })
    track(ContinuousReader.prototype, 'bookmark')
    track(ContinuousReader.prototype, 'apply')
    track(ContinuousReader.prototype, 'restore')
    track(ContinuousReader.prototype, 'goTo')
    track(renderer, 'goTo')
    track(renderer, 'setStyles')
    for (const section of view.book.sections) track(section, 'load')
    const dark = { foreground: '#eeeeee', background: '#111111' }
    const original = { foreground: '#1c1c1e', background: '#ffffff' }
    try {
        await reader.preview(dark)
        const night = paint()
        await reader.preview({ foreground: '#332211', background: '#fefefe' })
        const custom = paint()
        await reader.finishPreview(original)
        const cancelled = paint()
        await reader.preview(dark)
        await reader.finishPreview(dark, 37)
        await new Promise(resolve => requestAnimationFrame(resolve))
        return {
            calls, night, custom, cancelled, saved: paint(),
            stable: before === JSON.stringify(positions()) && docs().every((d,i) => d === initial[i]),
            reports: moves() - reports,
            done: window.__readerMessages.some(m => m.type === 'previewFinished' && m.request === 37 && m.ok),
            host: getComputedStyle(document.documentElement).backgroundColor,
        }
    } finally {
        for (const undo of restore) undo()
    }
}

// The normal synthetic EPUB exercises the actual sandboxed spine documents.
export async function checkReaderStyle(devtools) {
    const js = expression => devtools.evaluate(expression)
    const boundary = await js('(' + checkProseBoundary.toString() + ')()')
    assert.equal(boundary.marked, 6)
    assert.equal(boundary.adjacent, 2)
    assert.equal(boundary.excluded, 0)
    assert.deepEqual(boundary.rtl, ['start', 'rtl', '32px'])
    assert.deepEqual(boundary.vertical, ['0px', '32px', '4.8px'])
    const count = () => js("window.__readerMessages.filter(m => m.type === 'relocate').length")
    const update = (action, value) => js('window.reader.' + action + '(' + JSON.stringify(value) + ')')
    const original = { paragraphSpacing: null, letterSpacing: null, textIndent: null, justify: null,
        fontFamily: 'original', bold: false, fontSize: 100, marginInline: 6, marginBlock: 40,
        lineHeight: 1.6, foreground: '#1c1c1e', background: '#ffffff' }
    const getMetrics = () => js(`(() => {
        const root = document.querySelector('#reader-scroll')
        const doc = root ? root.querySelector('iframe[data-section="0"]').contentDocument
            : document.querySelector('foliate-view').renderer.getContents()[0].doc
        const paragraphs = [...doc.querySelectorAll('p')]
        const [first, second] = paragraphs
        const style = doc.defaultView.getComputedStyle(second)
        const image = doc.querySelector('img')
        return {
            height: style.lineHeight,
            size: parseFloat(style.fontSize),
            gap: second.getBoundingClientRect().top - first.getBoundingClientRect().bottom,
            indent: style.textIndent, spacing: style.letterSpacing,
            justify: style.textAlign, weight: style.fontWeight,
            heading: doc.defaultView.getComputedStyle(doc.querySelector('h1')).letterSpacing,
            image: image.getBoundingClientRect().width,
            paper: doc.defaultView.getComputedStyle(doc.documentElement).backgroundColor,
            markup: paragraphs.length,
        }
    })()`)
    const approx = (a, b, name) => assert.ok(Math.abs(a-b) < 0.6, name + ': ' + a + ' vs ' + b)
    const custom = { ...original, letterSpacing: 0.1, textIndent: 2, justify: true,
        paragraphSpacing: 0, bold: true, background: '#deebdb', fontFamily: 'serif' }
    for (const flow of ['paginated', 'scrolled']) {
        await update('apply', { ...original, flow })
        await js('window.reader.goTo(0)')
        await delay(180)
        await js('window.reader.next()')
        await delay(450)
        const result = await js('(' + checkPaint.toString() + ')()')
        assert.deepEqual(result.calls, [])
        assert.ok(result.stable && result.done, 'preserve geometry and acknowledge completion')
        assert.equal(result.reports, 0)
        assert.equal(result.host, 'rgb(17, 17, 17)')
        for (const colors of result.night)
            assert.deepEqual(colors, ['rgb(238, 238, 238)', 'rgb(17, 17, 17)'])
        assert.deepEqual(result.saved, result.night)
        for (const colors of result.custom)
            assert.deepEqual(colors, ['rgb(51, 34, 17)', 'rgb(254, 254, 254)'])
        for (const colors of result.cancelled)
            assert.deepEqual(colors, ['rgb(28, 28, 30)', 'rgb(255, 255, 255)'])
        await js('window.reader.goTo(1)')
        await delay(150)
        const paper = await js(`(() => {
            const doc = document.querySelector('#reader-scroll iframe[data-section="1"]')?.contentDocument
                ?? document.querySelector('foliate-view').renderer.getContents()[0].doc
            return doc.defaultView.getComputedStyle(doc.documentElement).backgroundColor
        })()`)
        assert.equal(paper, result.host, 'subsequent chapter uses saved palette')
        await update('apply', original)
        await js('window.reader.goTo(0)')
        await delay(180)
        const initial = await getMetrics()
        const before = await count()
        await update('preview', { paragraphSpacing: 1.5 })
        const spaced = await getMetrics()
        approx(spaced.gap, 1.5 * spaced.size, 'one paragraph gap')
        assert.equal(spaced.height, initial.height)
        assert.equal(spaced.spacing, initial.spacing)
        await update('preview', custom)
        const changed = await getMetrics()
        approx(changed.gap, 0, 'zero paragraph gap')
        approx(parseFloat(changed.spacing), changed.size * 0.1, 'letter spacing')
        approx(parseFloat(changed.indent), changed.size * 2, 'first line')
        assert.equal(changed.height, initial.height)
        assert.equal(changed.justify, 'justify')
        assert.equal(changed.weight, '700')
        assert.equal(changed.heading, initial.heading)
        assert.equal(changed.image, initial.image)
        assert.equal(changed.paper, 'rgb(222, 235, 219)')
        assert.equal(changed.markup, initial.markup)
        assert.equal(await count(), before, 'preview must not publish intermediate CFIs')
        await update('finishPreview', original)
        assert.deepEqual(await getMetrics(), initial)
    }

    await js(`Promise.all([reader.preview({fontSize:125}),
        reader.preview({fontSize:125,foreground:'#123456'}),reader.finishPreview({fontSize:125,foreground:'#112233'})])`)
    approx((await getMetrics()).size, 20, 'last complete draft retains font size')
    await update('apply', original)
    await delay(180)

    const anchor = () => js(`(() => {
        const root = document.querySelector('#reader-scroll')
        const frame = root.querySelector('iframe[data-section="0"]')
        const paragraphs = [...frame.contentDocument.querySelectorAll('p')]
        const top = frame.getBoundingClientRect().top
        const index = paragraphs.findIndex(p => p.getBoundingClientRect().bottom + top > 40)
        return { index, y: paragraphs[index].getBoundingClientRect().top + top }
    })()`)
    await js("document.querySelector('#reader-scroll').scrollTop = 1020")
    await delay(180)
    const saved = await anchor()
    assert.ok(saved.index > 2)
    // The paper and margins may change together when a pending slider edit
    // is flushed by a swatch. Use the same visible line as the old layout.
    const mixed = await js(`(async () => {
        const { ContinuousReader } = await import(new URL('./continuous_reader.js', location.href))
        const prototype = ContinuousReader.prototype
        const bookmark = prototype.bookmark
        const previous = window.__readerMessages.filter(m => m.type === 'relocate').at(-1).cfi
        const samples = []
        prototype.bookmark = function() {
            const saved = bookmark.call(this)
            samples.push({ margin: this.settings.marginBlock, sameLine: saved?.cfi === previous })
            return saved
        }
        try {
            await reader.preview({ background: '#fff1db', marginBlock: 120, fontSize: 125 })
            await reader.preview({ foreground: '#123abc', marginBlock: 72 })
            return samples
        } finally {
            prototype.bookmark = bookmark
        }
    })()`)
    assert.deepEqual(mixed, [{ margin: original.marginBlock, sameLine: true }])
    assert.equal((await getMetrics()).paper, 'rgb(255, 241, 219)')
    await update('finishPreview', original)
    const undone = await anchor()
    assert.equal(undone.index, saved.index)
    approx(undone.y, saved.y, 'cancel mixed paper and margin draft')
    const committed = { background: '#deebdb', marginBlock: 110, fontSize: 115 }
    await update('preview', committed)
    const previewed = await anchor()
    await update('finishPreview', committed)
    assert.deepEqual(await anchor(), previewed, 'save does not move the previewed page')
    assert.equal((await getMetrics()).paper, 'rgb(222, 235, 219)')
    await update('apply', original)
    await js("document.querySelector('#reader-scroll').scrollTop = 1020")
    await delay(180)
    const beforeSwitch = await anchor()
    await js(`Promise.all([reader.preview({fontSize:80}),reader.preview({fontSize:160}),
        reader.preview({paragraphSpacing:1.8,letterSpacing:0.15})])`)
    assert.ok(Math.abs((await anchor()).index - beforeSwitch.index) <= 1)
    await update('preview', { flow: 'paginated' })
    await update('finishPreview', { ...original, flow: 'scrolled' })
    const restored = await anchor()
    assert.equal(restored.index, beforeSwitch.index)
    approx(restored.y, beforeSwitch.y, 'cancel after switching modes')
    await update('apply', { ...original, flow:'paginated' })
    await js('window.reader.goTo(0)')
    await delay(200)
    assert.deepEqual(await js("window.__readerMessages.filter(m => m.type==='error')"), [])
}
