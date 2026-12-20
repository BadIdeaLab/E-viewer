import test from 'node:test'
import assert from 'node:assert/strict'
import { markSingleImageDocument, singleImageCSS } from '../../assets/library_reader/illustrations.js'

const element = (localName, ...childNodes) => ({
    nodeType: 1, localName, childNodes, attributes: new Set(),
    setAttribute(name) { this.attributes.add(name) },
})
const text = textContent => ({ nodeType: 3, textContent })

test('marks only a single image and its plain wrapper chain', () => {
    const image = element('img'), wrapper = element('div', text('\n'), image)
    const body = element('body', element('script'), wrapper, text(' '))
    assert.equal(markSingleImageDocument({ body }), true)
    assert.ok(body.attributes.has('data-reader-image-wrapper'))
    assert.ok(wrapper.attributes.has('data-reader-image-wrapper'))
    assert.ok(image.attributes.has('data-reader-single-image'))
})

for (const [label, body] of [
    ['caption', element('body', element('figure', element('img'), element('figcaption', text('Caption'))))],
    ['text', element('body', element('div', element('img'), text('Text')))],
    ['multiple images', element('body', element('div', element('img'), element('img')))],
    ['SVG', element('body', element('svg', element('text', text('SVG text'))))],
    ['empty', element('body', text(' '))],
]) test(`leaves ${label} untouched`, () => {
    assert.equal(markSingleImageDocument({ body }), false)
    assert.equal(body.attributes.size, 0)
})

test('normalization styles apply only in paginated mode', () => {
    assert.equal(singleImageCSS('scrolled'), '')
    assert.match(singleImageCSS('paginated'), /object-fit: contain/)
    assert.doesNotMatch(singleImageCSS('paginated'), /overflow:\s*hidden/)
})
