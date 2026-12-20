import assert from 'node:assert/strict'
import { afterEach, test } from 'node:test'
import { installReaderCompatibility } from '../../assets/library_reader/compatibility.js'

const methods = [[Object, 'groupBy'], [Map, 'groupBy'], [Array.prototype, 'findLastIndex']]
const originals = methods.map(([target, name]) => Object.getOwnPropertyDescriptor(target, name))
afterEach(() => methods.forEach(([target, name], index) => Object.defineProperty(target, name, originals[index])))
const fallback = () => {
    for (const [target, name] of methods) delete target[name]
    installReaderCompatibility()
}

test('native methods are retained, even when only one API is missing', () => {
    installReaderCompatibility()
    methods.forEach(([target, name], index) => assert.equal(target[name], originals[index].value))
    delete Map.groupBy
    installReaderCompatibility()
    assert.equal(Object.groupBy, originals[0].value)
    assert.equal(Array.prototype.findLastIndex, originals[2].value)
    assert.equal(typeof Map.groupBy, 'function')
})

test('object grouping safely handles special names, symbols and one-time key coercion', () => {
    fallback()
    const symbol = Symbol('metadata')
    let conversions = 0
    const symbolObject = { [Symbol.toPrimitive]() { conversions++; return symbol } }
    const values = ['__proto__', 'constructor', '__proto__', symbolObject]
    const groups = Object.groupBy(values, value => value)
    assert.equal(Object.getPrototypeOf(groups), null)
    assert.deepEqual(groups.__proto__, ['__proto__', '__proto__'])
    assert.deepEqual(groups.constructor, ['constructor'])
    assert.deepEqual(groups[symbol], [symbolObject])
    assert.equal(conversions, 1)
    assert.equal(Object.getOwnPropertyDescriptor(groups, symbol).enumerable, true)
})

test('grouping accepts iterables and supplies values and indices with undefined this', () => {
    fallback()
    for (const groupBy of [Object.groupBy, Map.groupBy]) {
        const visited = []
        groupBy('🍵a', function (value, index) {
            assert.equal(this, undefined)
            assert.equal(arguments.length, 2)
            visited.push([value, index])
            return index
        })
        assert.deepEqual(visited, [['🍵', 0], ['a', 1]])
    }
})

test('map grouping preserves object identity, NaN, zero and insertion order', () => {
    fallback()
    const a = {}, b = {}
    const groups = Map.groupBy(new Set([a, b, NaN, -0, 1]), value => value)
    assert.deepEqual([...groups.keys()], [a, b, NaN, 0, 1])
    assert.deepEqual(groups.get(a), [a])
    assert.deepEqual(groups.get(b), [b])
    const zeros = Map.groupBy([-0, 0, NaN, NaN], value => value)
    assert.equal(zeros.size, 2)
    assert.equal(zeros.get(0).length, 2)
    assert.equal(zeros.get(NaN).length, 2)
})

test('grouping matches native results for empty and mixed primitive inputs', () => {
    fallback()
    const inputs = [[], [1, 2, 3, 4], [null, undefined, true, 'null', 0, '0']]
    for (const input of inputs) {
        const callback = value => typeof value === 'number' ? value % 2 : value
        assert.deepEqual(Object.groupBy(input, callback), originals[0].value(input, callback))
        assert.deepEqual(Map.groupBy(input, callback), originals[1].value(input, callback))
    }
})

test('grouping validates inputs and closes iterators when a callback throws', () => {
    fallback()
    for (const groupBy of [Object.groupBy, Map.groupBy]) {
        assert.throws(() => groupBy(null, () => 0), TypeError)
        assert.throws(() => groupBy([], null), TypeError)
        assert.throws(() => groupBy({}, () => 0), TypeError)
        let closed = false
        function* input() { try { yield 1; yield 2 } finally { closed = true } }
        const error = new Error('callback failed')
        assert.throws(() => groupBy(input(), () => { throw error }), candidate => candidate === error)
        assert.equal(closed, true)
    }
})

test('object key conversion errors also close the input iterator', () => {
    fallback()
    let closed = false
    function* input() { try { yield 1 } finally { closed = true } }
    assert.throws(() => Object.groupBy(input(), () => ({ [Symbol.toPrimitive]() { throw new Error('bad key') } })), /bad key/)
    assert.equal(closed, true)
})

test('reverse search visits sparse slots, uses thisArg and supports array-like objects', () => {
    fallback()
    const context = {}
    const object = { 0: 'a', 2: 'b', length: 3 }
    const visited = []
    assert.equal(Array.prototype.findLastIndex.call(object, function (value, index, target) {
        assert.equal(this, context); assert.equal(target, object)
        visited.push([value, index])
        return value === 'a'
    }, context), 0)
    assert.deepEqual(visited, [['b', 2], [undefined, 1], ['a', 0]])
    assert.equal([, ,].findLastIndex(value => value === undefined), 1)
    assert.equal([1, 2].findLastIndex(value => value === 3), -1)
})

test('reverse search snapshots length but reads values at callback time', () => {
    fallback()
    const values = [1, 2, 3]
    const visited = []
    values.findLastIndex((value, index) => {
        visited.push([value, index])
        if (index === 2) { values.push(4); values[1] = 9 }
        return false
    })
    assert.deepEqual(visited, [[3, 2], [9, 1], [1, 0]])
})

test('reverse search applies length coercion and rejects invalid receivers and callbacks', () => {
    fallback()
    const find = Array.prototype.findLastIndex
    for (const length of [NaN, -3, 0, '2.9', Infinity]) {
        const object = { length }
        assert.equal(find.call(object, () => true), originals[2].value.call(object, () => true))
    }
    assert.throws(() => find.call(null, () => true), TypeError)
    assert.throws(() => find.call({ length: 1n }, () => true), TypeError)
    assert.throws(() => find.call([], null), TypeError)
})

test('installed methods have builtin-style descriptors and are not constructors', () => {
    fallback()
    for (const [target, name] of methods) {
        const descriptor = Object.getOwnPropertyDescriptor(target, name)
        assert.equal(descriptor.enumerable, false)
        assert.equal(descriptor.writable, true)
        assert.equal(descriptor.configurable, true)
        assert.equal(descriptor.value.name, name)
        assert.throws(() => Reflect.construct(descriptor.value, []), TypeError)
    }
    assert.equal(Object.groupBy.length, 2)
    assert.equal(Map.groupBy.length, 2)
    assert.equal(Array.prototype.findLastIndex.length, 1)
    assert.equal(Array.prototype[Symbol.unscopables].findLastIndex, true)
})
