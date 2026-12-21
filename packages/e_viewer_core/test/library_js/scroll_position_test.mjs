import assert from 'node:assert/strict'
import test from 'node:test'
import { adjacent, windowIndices, scrollWindow, slotAt } from '../../assets/library_reader/scroll_position.js'

const sections = [{}, { linear: 'no' }, {}, {}, { linear: 'no' }, {}]

test('preloads in travel order, excluding non-linear sections', () => {
    assert.deepEqual(windowIndices(sections, 2, 1), [2, 3, 0])
    assert.deepEqual(windowIndices(sections, 2, -1), [2, 0, 3])
    assert.deepEqual(windowIndices(sections, 3, 1), [3, 5, 2])
})

test('an explicit navigation to non-linear content keeps both neighbours', () => {
    assert.deepEqual(windowIndices(sections, 1, 1), [1, 2, 0])
})

test('reading never wraps around the ends', () => {
    assert.equal(adjacent(sections, 0, -1), -1)
    assert.equal(adjacent(sections, 5, 1), -1)
    assert.deepEqual(windowIndices(sections, 0, 1), [0, 2])
    assert.deepEqual(windowIndices(sections, 5, 1), [5, 3])
    assert.deepEqual(windowIndices([{}], 0, 1), [0])
})

test('visible slots take priority over preparing one more in either direction', () => {
    const book = [{}, {}, {}, {}, {}, {}]
    assert.deepEqual(scrollWindow(book, [2, 3, 4], 1), [2, 3, 4, 5])
    assert.deepEqual(scrollWindow(book, [2, 3, 4], -1), [2, 3, 4, 1])
    assert.deepEqual(scrollWindow(book, [2, 3], -1), [2, 3, 1])
    assert.deepEqual(scrollWindow(sections, [2], -1), [2, 0, 3])
    assert.deepEqual(scrollWindow(sections, [3, 5], 1), [3, 5])
})

test('lookup handles empty slots, overscroll and a fling over many measured sections', () => {
    const slots = Array.from({ length: 64 }, (_, i) => ({ offsetTop: i * 400, offsetHeight: 400 }))
    assert.equal(slotAt(slots, -20), 0)
    assert.equal(slotAt(slots, 399.9), 0)
    assert.equal(slotAt(slots, 400), 1)
    assert.equal(slotAt(slots, 58 * 400 + 1), 58)
    assert.equal(slotAt(slots, 64 * 400 + 100), 63)
})
