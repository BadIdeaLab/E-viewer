import assert from 'node:assert/strict'
import test from 'node:test'
import { needsReflow, normalizeStyle, proseCSS } from '../../assets/library_reader/reader_style.js'

test('as published is different from explicitly clearing a property', () => {
    assert.equal(proseCSS(normalizeStyle({})), '')
    const css = proseCSS(normalizeStyle({ paragraphSpacing: 0, letterSpacing: 0, textIndent: 0, justify: false }))
    assert.match(css, /margin-block-start: 0em/)
    assert.match(css, /margin-block-end: 0 /)
    assert.match(css, /letter-spacing: 0em/)
    assert.match(css, /text-indent: 0em/)
    assert.match(css, /text-align: start/)
    assert.doesNotMatch(css, /line-height/)
})

test('only bounded values and known font names reach the CSS', () => {
    const bad = normalizeStyle({
        paragraphSpacing: -1, textIndent: 4, letterSpacing: Infinity,
        foreground: '#cccccc;}', background: 'url(bad)', fontFamily: 'serif;}', justify: 'false',
        fontSize: '100', marginBlock: 500, marginInline: null, lineHeight: NaN,
    })
    assert.deepEqual(bad, normalizeStyle({}))
    assert.equal(proseCSS(bad), '')
    const css = proseCSS(normalizeStyle({
        fontFamily: 'system', bold: true, paragraphSpacing: 2, letterSpacing: 0.3,
        textIndent: 3, justify: true,
    }))
    assert.match(css, /font-family: system-ui, sans-serif/)
    assert.match(css, /font-weight: bold/)
    assert.match(css, /text-align: justify/)
    assert.match(css, /margin-block-start: 2em/)
    assert.match(css, /letter-spacing: 0.3em/)
    assert.match(css, /text-indent: 3em/)
})

test('only geometry changes reflow normalized settings', () => {
    const source = normalizeStyle({})
    const paint = normalizeStyle({ foreground: '#abcdef', background: '#202020', animated: false })
    assert.equal(needsReflow(source, paint), false)
    assert.equal(needsReflow(source, source), false)
    for (const change of [{ letterSpacing: 0 }, { bold: true }, { marginBlock: 0 },
        { fontSize: 125 }, { flow: 'scrolled' }, { justify: false }, { fontFamily: 'mono' }])
        assert.equal(needsReflow(source, normalizeStyle({ ...paint, ...change })), true)
})
