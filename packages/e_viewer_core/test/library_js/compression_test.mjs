// Node 22+; no npm dependencies. Uses the actual vendored ZIP reader and codec.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { deflateRawSync } from 'node:zlib'
import { BlobReader, BlobWriter, ZipReader } from '../../assets/foliate/vendor/zip.js'
import { configureZipDecompression, supportsDeflateRaw } from '../../assets/library_reader/compression.js'

const crc32 = bytes => {
    let crc = -1
    for (const byte of bytes) {
        crc ^= byte
        for (let bit = 0; bit < 8; bit++) crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0)
    }
    return (crc ^ -1) >>> 0
}

// A single-entry ZIP fixture, encoded independently from the reader under test.
const zipFixture = (content, compressed = deflateRawSync(content)) => {
    const name = Buffer.from('chapter.xhtml')
    const local = Buffer.alloc(30)
    local.writeUInt32LE(0x04034b50)
    local.writeUInt16LE(20, 4)
    local.writeUInt16LE(8, 8)
    local.writeUInt32LE(crc32(content), 14)
    local.writeUInt32LE(compressed.length, 18)
    local.writeUInt32LE(content.length, 22)
    local.writeUInt16LE(name.length, 26)
    const central = Buffer.alloc(46)
    central.writeUInt32LE(0x02014b50)
    central.writeUInt16LE(20, 4)
    central.writeUInt16LE(20, 6)
    central.writeUInt16LE(8, 10)
    central.writeUInt32LE(crc32(content), 16)
    central.writeUInt32LE(compressed.length, 20)
    central.writeUInt32LE(content.length, 24)
    central.writeUInt16LE(name.length, 28)
    const end = Buffer.alloc(22)
    end.writeUInt32LE(0x06054b50)
    end.writeUInt16LE(1, 8)
    end.writeUInt16LE(1, 10)
    end.writeUInt32LE(central.length + name.length, 12)
    end.writeUInt32LE(local.length + name.length + compressed.length, 16)
    return new Blob([local, name, compressed, central, name, end])
}

const extract = async blob => {
    const reader = new ZipReader(new BlobReader(blob))
    try {
        const [entry] = await reader.getEntries()
        const result = await entry.getData(new BlobWriter(), { checkSignature: true })
        return Buffer.from(await result.arrayBuffer())
    } finally { await reader.close() }
}

class PartialDecompressionStream {
    constructor(format) {
        if (format === 'deflate-raw') throw new TypeError("Unsupported compression format: 'deflate-raw'")
        return new DecompressionStream(format)
    }
}

test('probes the raw format rather than constructor presence', () => {
    assert.equal(supportsDeflateRaw(PartialDecompressionStream), false)
    assert.equal(supportsDeflateRaw(null), false)
    assert.equal(supportsDeflateRaw(false), false)
    assert.equal(supportsDeflateRaw(DecompressionStream), true)
})

test('supported environments retain native ZIP decompression', async () => {
    let constructed = 0
    class NativeStream extends DecompressionStream {
        constructor(format) { super(format); constructed++ }
    }
    assert.equal(await configureZipDecompression(NativeStream), 'native')
    const content = Buffer.from('<p>繁體中文 EPUB, native decoding.</p>'.repeat(100))
    assert.deepEqual(await extract(zipFixture(content)), content)
    assert.ok(constructed >= 2, 'native constructor must be used for the probe and ZIP data')
})

for (const [name, constructor] of [['partial API', PartialDecompressionStream], ['missing API', null]]) {
    test(`${name} uses offline JavaScript decoding`, async () => {
        assert.equal(await configureZipDecompression(constructor), 'javascript')
        const content = Buffer.from('<p>繁體中文 EPUB, offline fallback.</p>'.repeat(100))
        assert.deepEqual(await extract(zipFixture(content)), content)
    })
}

test('fallback handles multiple compressed input chunks and empty entries', async () => {
    await configureZipDecompression(null)
    const content = Buffer.alloc(1024 * 1024)
    let value = 0x12345678
    for (let i = 0; i < content.length; i++) {
        value ^= value << 13; value ^= value >>> 17; value ^= value << 5
        content[i] = value & 255
    }
    assert.ok(deflateRawSync(content).length > 65536)
    assert.deepEqual(await extract(zipFixture(content)), content)
    assert.deepEqual(await extract(zipFixture(Buffer.alloc(0))), Buffer.alloc(0))
})

test('fallback reports corrupt compressed content instead of returning a book', async () => {
    await configureZipDecompression(null)
    await assert.rejects(extract(zipFixture(Buffer.from('damaged entry'), Buffer.from([7]))))
})
