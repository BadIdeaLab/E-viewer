import assert from 'node:assert/strict'
import { setTimeout as delay } from 'node:timers/promises'

// The synthetic cover is square. Probe its letterbox at the edges of the
// turn zones too, and the separate top/bottom margins outside the iframe.
const checkIllustrationTaps = async (devtools, width, height, margin) => {
    const portrait = height > width
    const points = portrait
        ? [[width * .25, height * .25], [width * .75, height * .75]]
        : [[width * .22, height / 2], [width * .78, height / 2]]
    const tap = async (x, y, expected) => {
        const start = await devtools.evaluate('window.__readerMessages.length')
        await devtools.send('Input.dispatchTouchEvent', {
            type: 'touchStart', touchPoints: [{ x, y, id: 1 }],
        })
        await delay(35)
        await devtools.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
        await delay(150)
        const result = await devtools.evaluate(`(() => {
            const dialog = document.querySelector('dialog[open]')
            const messages = window.__readerMessages.slice(${start}).map(m => m.type)
                .filter(t => t === 'tap' || t === 'image' || t === 'error')
            const index = document.querySelector('foliate-view').renderer.getContents()[0].index
            if (dialog) dialog.close()
            return { messages, index, enlarged: Boolean(dialog) }
        })()`)
        assert.deepEqual(result, { messages: [expected], index: 0, enlarged: expected === 'image' },
            `tap at (${x}, ${y}) in ${width}x${height} margin=${margin}`)
    }
    for (const [x, y] of points) await tap(x, y, 'tap')
    await tap(width / 2, height / 2, 'image')
    await tap(width / 2, margin / 2, 'tap')
    await tap(width / 2, height - margin / 2, 'tap')
}

export const checkReaderIllustrations = async (devtools, userBook) => {
    // Measure settled layout; the separate pointer checks exercise animation.
    await devtools.evaluate('window.reader.apply({ animated: false })')
    if (!userBook) await devtools.send('Emulation.setTouchEmulationEnabled', { enabled: true })
    const indices = userBook ? [4, 5, 6, 10, 12] : [0]
    for (const [width, height] of [[1280, 696], [390, 844]]) {
        await devtools.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false })
        for (const marginBlock of [20, 60]) {
            await devtools.evaluate(`window.reader.apply({ marginBlock: ${marginBlock} })`)
            for (const index of indices) {
                await devtools.evaluate(`document.querySelector('foliate-view').renderer.goTo({ index: ${index}, anchor: 0 })`)
                await delay(200)
                const result = await devtools.evaluate(`(() => {
                    const renderer = document.querySelector('foliate-view').renderer;
                    const doc = renderer.getContents()[0].doc, img = doc.querySelector('img');
                    const rect = img.getBoundingClientRect();
                    return { pages: renderer.pages, page: renderer.page, loaded: img.complete && img.naturalWidth > 0,
                        marked: img.hasAttribute('data-reader-single-image'),
                        fits: rect.top >= 0 && rect.bottom <= doc.defaultView.innerHeight && rect.width > 0 };
                })()`)
                // The engine includes two non-content sentinel pages for chapter transitions.
                assert.equal(result.pages, 3, `one illustration page: ${JSON.stringify({ index, width, height, marginBlock, result })}`)
                assert.ok(result.loaded && result.marked && result.fits)
                if (!userBook) await checkIllustrationTaps(devtools, width, height, marginBlock)
                await devtools.evaluate('window.reader.next()')
                assert.equal(await devtools.evaluate("document.querySelector('foliate-view').renderer.getContents()[0].index"), index + 1, 'one next must leave the illustration')
                await devtools.evaluate('window.reader.prev()')
                assert.equal(await devtools.evaluate("document.querySelector('foliate-view').renderer.getContents()[0].index"), index, 'one previous must return to the illustration')
            }
        }
    }
    if (!userBook) await devtools.send('Emulation.setTouchEmulationEnabled', { enabled: false })
    await devtools.evaluate("window.reader.apply({ flow: 'scrolled' })")
    await delay(200)
    assert.equal(await devtools.evaluate(`(() => {
        const doc = document.querySelector('#reader-scroll iframe[data-section="${indices.at(-1)}"]').contentDocument;
        if (!doc.querySelector('img')) throw new Error('Expected an illustration chapter');
        return [...doc.querySelectorAll('style')].some(style => style.textContent.includes('[data-reader-image-wrapper]'));
    })()`), false, 'scrolled mode must not apply the single-page stylesheet')
    await devtools.send('Emulation.clearDeviceMetricsOverride')
    await devtools.evaluate("window.reader.apply({ flow: 'paginated', marginBlock: 40, animated: true })")
    await devtools.evaluate(`document.querySelector('foliate-view').renderer.goTo({ index: ${userBook ? 9 : 1}, anchor: 0 })`)
    assert.equal(await devtools.evaluate("document.querySelector('foliate-view').renderer.getContents()[0].doc.querySelectorAll('[data-reader-image-wrapper]').length"), 0, 'text chapters must keep their layout')
    console.log(JSON.stringify({ illustrations: 'passed', sections: indices.length, orientations: 2 }))
}
