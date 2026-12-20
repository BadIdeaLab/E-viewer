// Only the newer ECMAScript methods used by the pinned EPUB engine.
// Loaded synchronously before foliate; native implementations are preserved.
const installIfMissing = (target, name, value) => {
    if (typeof target[name] === 'function') return
    Object.defineProperty(target, name, { value, writable: true, configurable: true })
}

const groupItems = (items, callback, append) => {
    if (items == null) throw new TypeError('Cannot group null or undefined')
    if (typeof callback !== 'function') throw new TypeError('Grouping callback must be a function')
    let index = 0
    // for..of also closes an iterator if the callback or key conversion throws.
    for (const value of items) {
        if (index >= Number.MAX_SAFE_INTEGER) throw new TypeError('Too many items')
        append(callback(value, index++), value)
    }
}

const objectMethods = {
    groupBy(items, callback) {
        const groups = Object.create(null)
        groupItems(items, callback, (key, value) => {
            // Computed keys perform ToPropertyKey once, including objects that
            // convert to Symbols. A null prototype makes __proto__ a safe key.
            const property = Reflect.ownKeys({ [key]: null })[0]
            if (groups[property] === undefined) groups[property] = [value]
            else groups[property].push(value)
        })
        return groups
    },
}

const mapMethods = {
    groupBy(items, callback) {
        const groups = new Map()
        groupItems(items, callback, (key, value) => {
            // Map retains object identity and SameValueZero semantics.
            if (groups.has(key)) groups.get(key).push(value)
            else groups.set(key, [value])
        })
        return groups
    },
}

const arrayMethods = {
    findLastIndex(predicate) {
        if (this == null) throw new TypeError('Cannot search null or undefined')
        const object = Object(this)
        const numericLength = +object.length
        const length = Number.isNaN(numericLength) || numericLength <= 0 ? 0
            : Math.min(Math.floor(numericLength), Number.MAX_SAFE_INTEGER)
        if (typeof predicate !== 'function') throw new TypeError('Predicate must be a function')
        const thisArg = arguments[1]
        for (let index = length - 1; index >= 0; index--) {
            // Empty slots are visited, and length is read only once.
            if (Reflect.apply(predicate, thisArg, [object[index], index, object])) return index
        }
        return -1
    },
}

export const installReaderCompatibility = () => {
    installIfMissing(Object, 'groupBy', objectMethods.groupBy)
    installIfMissing(Map, 'groupBy', mapMethods.groupBy)
    if (typeof Array.prototype.findLastIndex !== 'function') {
        installIfMissing(Array.prototype, 'findLastIndex', arrayMethods.findLastIndex)
        const unscopables = Array.prototype[Symbol.unscopables]
        if (unscopables) unscopables.findLastIndex = true
    }
}

installReaderCompatibility()
