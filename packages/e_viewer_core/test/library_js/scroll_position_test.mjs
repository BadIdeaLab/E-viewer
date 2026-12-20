import assert from 'node:assert/strict'
import test from 'node:test'
import { adjacent, windowIndices } from '../../assets/library_reader/scroll_position.js'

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
