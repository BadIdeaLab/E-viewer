import { configure } from '../foliate/vendor/zip.js'

// Some WebViews expose DecompressionStream but only accept gzip/deflate.
// Probe the exact ZIP format, not merely the presence of the constructor.
export const supportsDeflateRaw = (Stream = globalThis.DecompressionStream) => {
    if (typeof Stream !== 'function') return false
    try {
        new Stream('deflate-raw')
        return true
    } catch {
        return false
    }
}

export const configureZipDecompression = async (
    NativeStream = globalThis.DecompressionStream,
) => {
    if (supportsDeflateRaw(NativeStream)) {
        configure({
            useWebWorkers: false,
            useCompressionStream: true,
            DecompressionStream: NativeStream,
        })
        return 'native'
    }

    const { Inflate } = await import('./vendor/fflate.js')
    class RawDeflateStream extends TransformStream {
        constructor(format) {
            if (format !== 'deflate-raw') throw new TypeError(`Unsupported compression format: ${format}`)
            let inflater
            super({
                start(controller) {
                    inflater = new Inflate(chunk => {
                        if (chunk.length) controller.enqueue(chunk)
                    })
                },
                transform(chunk) { inflater.push(chunk, false) },
                flush() { inflater.push(new Uint8Array(0), true) },
            })
        }
    }
    // DecompressionStreamZlib is the fallback hook of the pinned zip.js build.
    // Register both so neither missing nor partially supported native APIs
    // can cause zip.js to retry an unavailable native decoder.
    configure({
        useWebWorkers: false,
        useCompressionStream: true,
        DecompressionStream: RawDeflateStream,
        DecompressionStreamZlib: RawDeflateStream,
    })
    return 'javascript'
}
