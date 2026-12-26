// Browser regression driver for test/library/reader_browser_test.dart.
// Node 22+ and a Chromium browser; no npm dependencies or profile reuse.
import assert from 'node:assert/strict'
import { spawn } from 'node:child_process'
import { existsSync } from 'node:fs'
import { mkdtemp, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { basename, dirname, join, resolve } from 'node:path'
import { setTimeout as delay } from 'node:timers/promises'
import { checkReaderGestures } from './library_reader_gesture_checks.mjs'
import { checkReaderIllustrations } from './library_reader_illustration_checks.mjs'
import { checkScrollPlates } from './library_reader_plate_checks.mjs'
import { checkTrace } from './library_reader_trace_checks.mjs'
import { checkReaderOpening } from './library_reader_opening_checks.mjs'
import { checkReaderStyle } from './library_reader_style_checks.mjs'
import { checkContinuousReader } from './library_reader_scroll_checks.mjs'

const args = Object.fromEntries(process.argv.slice(2).map(arg => {
    const split = arg.indexOf('=')
    return [arg.slice(0, split), arg.slice(split + 1)]
}))
const mode = args['--mode'] ?? 'native'
assert.ok(['native', 'partial', 'missing', 'legacy'].includes(mode))
const userBook = args['--user-book'] === 'true'
const browserPath = process.env.READER_BROWSER ?? [
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    'C:/Program Files/Google/Chrome/Application/chrome.exe',
    '/usr/bin/chromium', '/usr/bin/chromium-browser', '/usr/bin/google-chrome',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
].find(existsSync)
assert.ok(browserPath, 'Set READER_BROWSER to a Chromium executable')
assert.equal(new URL(args['--url']).hostname, '127.0.0.1')

class DevTools {
    constructor(socket) {
        this.socket = socket
        this.nextId = 0
        this.requests = new Map()
        this.urls = []
        socket.addEventListener('message', ({ data }) => {
            const message = JSON.parse(data)
            if (message.method === 'Network.requestWillBeSent') this.urls.push(message.params.request.url)
            const pending = this.requests.get(message.id)
            if (!pending) return
            this.requests.delete(message.id)
            clearTimeout(pending.timer)
            if (message.error) pending.reject(new Error(JSON.stringify(message.error)))
            else pending.resolve(message.result)
        })
    }
    send(method, params = {}, sessionId = this.sessionId) {
        return new Promise((resolve, reject) => {
            const id = ++this.nextId
            const timer = setTimeout(() => {
                this.requests.delete(id)
                reject(new Error(`DevTools timeout: ${method}`))
            }, 15000)
            this.requests.set(id, { resolve, reject, timer })
            this.socket.send(JSON.stringify({ id, method, params, sessionId: sessionId || undefined }))
        })
    }
    async evaluate(expression) {
        const result = await this.send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })
        if (result.exceptionDetails) throw new Error(JSON.stringify(result.exceptionDetails))
        return result.result.value
    }
    close() {
        for (const pending of this.requests.values()) {
            clearTimeout(pending.timer)
            pending.reject(new Error('Browser closed'))
        }
        this.requests.clear()
        this.socket.close()
    }
}

const waitFor = async (description, predicate) => {
    const deadline = Date.now() + 12000
    while (Date.now() < deadline) {
        if (await predicate()) return
        await delay(40)
    }
    throw new Error(`Timed out waiting for ${description}`)
}

const profile = await mkdtemp(join(tmpdir(), 'e-viewer-reader-check-'))
let browser, devtools
try {
    browser = spawn(browserPath, [
        // Edge 159 can relaunch outside the child's stderr pipe on Windows.
        // Keep the DevTools endpoint and shutdown tied to this test process.
        ...(process.platform === 'win32' && basename(browserPath).toLowerCase() === 'msedge.exe'
            ? ['--edge-skip-compat-layer-relaunch'] : []),
        '--headless=new', '--disable-gpu', '--disable-extensions', '--disable-component-extensions-with-background-pages',
        '--no-first-run', '--no-default-browser-check',
        '--remote-debugging-port=0', '--remote-debugging-address=127.0.0.1',
        `--user-data-dir=${profile}`, 'about:blank',
    ], { windowsHide: true, stdio: ['ignore', 'ignore', 'pipe'] })
    const endpoint = await new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error('Browser startup timed out')), 15000)
        let stderr = ''
        browser.stderr.on('data', chunk => {
            stderr += chunk
            const match = stderr.match(/DevTools listening on (ws:\/\/[^\s]+)/)
            if (match) { clearTimeout(timer); resolve(match[1]) }
        })
        browser.once('error', error => { clearTimeout(timer); reject(error) })
        browser.once('exit', code => { clearTimeout(timer); reject(new Error(`Browser exited ${code}: ${stderr.slice(-1000)}`)) })
    })
    const socket = new WebSocket(endpoint)
    await new Promise((resolve, reject) => {
        socket.addEventListener('open', resolve, { once: true })
        socket.addEventListener('error', reject, { once: true })
    })
    devtools = new DevTools(socket)
    const { targetId } = await devtools.send('Target.createTarget', { url: 'about:blank' })
    const { sessionId } = await devtools.send('Target.attachToTarget', { targetId, flatten: true })
    devtools.sessionId = sessionId
    await devtools.send('Runtime.enable')
    await devtools.send('Page.enable')
    await devtools.send('Network.enable')
    await devtools.send('Emulation.setDeviceMetricsOverride', {
        width: userBook ? 1280 : 800, height: userBook ? 696 : 600, deviceScaleFactor: 1, mobile: false,
    })
    await devtools.send('Page.addScriptToEvaluateOnNewDocument', { source: `
        window.__readerMessages = [];
        window.__readerBlobs = new Set();
        const createURL = URL.createObjectURL.bind(URL), revokeURL = URL.revokeObjectURL.bind(URL);
        URL.createObjectURL = blob => {
            const url = createURL(blob);
            window.__readerBlobs.add(url);
            return url;
        };
        URL.revokeObjectURL = url => { window.__readerBlobs.delete(url); revokeURL(url) };
        window.__cspViolations = [];
        window.ReaderBridge = { postMessage: message => window.__readerMessages.push(JSON.parse(message)) };
        window.addEventListener('securitypolicyviolation', event => window.__cspViolations.push(event.violatedDirective));
        const mode = ${JSON.stringify(mode)};
        if (mode === 'missing') delete window.DecompressionStream;
        if (mode === 'legacy') {
            delete Object.groupBy;
            delete Map.groupBy;
            delete Array.prototype.findLastIndex;
        }
        if (mode === 'partial' || mode === 'legacy') {
            const NativeStream = window.DecompressionStream;
            window.DecompressionStream = class {
                constructor(format) {
                    if (format === 'deflate-raw') throw new TypeError("Unsupported compression format: 'deflate-raw'");
                    return new NativeStream(format);
                }
            };
        }
    ` })

    const messages = () => devtools.evaluate('window.__readerMessages ?? []')
    const waitMessage = type => waitFor(type, async () => {
        const received = await messages()
        assert.deepEqual(received.filter(m => m.type === 'error'), [], 'reader must not report errors')
        return received.some(m => m.type === type)
    })
    await devtools.send('Page.navigate', { url: args['--url'] })
    await waitMessage('ready')
    await devtools.evaluate(`window.reader.open(${JSON.stringify(args['--book'])}, null)`)
    await waitMessage('opened')
    const opened = (await messages()).find(m => m.type === 'opened')
    assert.deepEqual((await messages()).slice(0, 2).map(m => m.type), ['ready', 'opened'])
    if (userBook) assert.ok(typeof opened.title === 'string' && opened.title.length > 0)
    else assert.equal(opened.title, 'Compatibility Test')
    assert.equal(opened.decompression, mode === 'native' ? 'native' : 'javascript')
    assert.equal(opened.sections, userBook ? 31 : args['--scroll'] === 'true' ? 6 : 2)
    assert.ok(opened.toc.length >= 2)
    if (args['--scroll'] === 'true') {
        await checkContinuousReader(devtools, userBook, async cfi => {
            await devtools.evaluate('window.__readerMessages = []')
            await devtools.send('Page.reload', { ignoreCache: true })
            await waitMessage('ready')
            await devtools.evaluate("window.reader.apply({ flow:'scrolled' })")
            await devtools.evaluate(`window.reader.open(${JSON.stringify(args['--book'])}, ${JSON.stringify(cfi)})`)
            await waitMessage('opened')
        })
        assert.deepEqual(await devtools.evaluate('window.__cspViolations'), [])
    }
    const doc = "document.querySelector('foliate-view').renderer.getContents()[0]?.doc"
    if (args['--scroll'] === 'true') await devtools.evaluate('window.reader.goTo(0)')
    await waitFor('illustration decoding', () => devtools.evaluate(`(() => {
        const image = ${doc}?.querySelector('img');
        return Boolean(image?.complete && image.naturalWidth > 0);
    })()`))
    await devtools.evaluate(`${doc}.querySelector('img').click()`)
    assert.equal(await devtools.evaluate("Boolean(document.querySelector('dialog[open]'))"), true)
    await devtools.evaluate("document.querySelector('dialog').close()")
    if (args['--gestures'] === 'true') await checkReaderGestures(devtools)
    if (args['--illustrations'] === 'true') await checkReaderIllustrations(devtools, false)

    if (!userBook && mode === 'native') await checkReaderStyle(devtools)
    const previous = (await messages()).filter(m => m.type === 'relocate').at(-1)?.cfi
    await devtools.evaluate('window.reader.next()')
    await waitFor('page turn', async () => (await messages()).filter(m => m.type === 'relocate').at(-1)?.cfi !== previous)
    const tocTarget = opened.toc.find(item => typeof item.href === 'string' && item.href.length > 0)
    assert.ok(tocTarget, 'the table of contents must have a navigable entry')
    await devtools.evaluate(`window.reader.goTo(${JSON.stringify(tocTarget.href)})`)
    const lastSection = await devtools.evaluate(`(async () => {
        const view = document.querySelector('foliate-view');
        const expected = view.book.sections.reduce((last, section, index) => section.linear !== 'no' ? index : last, -1);
        await view.renderer.lastSection();
        return { expected, actual: view.renderer.getContents()[0].index };
    })()`)
    assert.equal(lastSection.actual, lastSection.expected, 'last chapter navigation must work without native findLastIndex')
    await devtools.evaluate('window.reader.goToFraction(0.8)')
    await waitFor('progress jump', async () => {
        const position = (await messages()).filter(m => m.type === 'relocate').at(-1)
        return Math.abs((position?.fraction ?? -1) - 0.8) < 0.04
    })
    const saved = (await messages()).filter(m => m.type === 'relocate').at(-1)
    assert.ok(saved.cfi?.startsWith('epubcfi('))

    // Reload the real host page and restore the same location through its API.
    await devtools.evaluate('window.__readerMessages = []')
    await devtools.send('Page.reload', { ignoreCache: true })
    await waitMessage('ready')
    await devtools.evaluate(`window.reader.open(${JSON.stringify(args['--book'])}, ${JSON.stringify(saved.cfi)})`)
    await waitMessage('opened')
    const restored = (await messages()).filter(m => m.type === 'relocate').at(-1)
    // Percentage estimates can change as sections reflow. Compare the precise
    // start-of-page CFI anchor, not the size estimate or the page's end range.
    const anchors = await devtools.evaluate(`(async () => {
        const { collapse } = await import(new URL('../foliate/epubcfi.js', location.href));
        return [collapse(${JSON.stringify(saved.cfi)}), collapse(${JSON.stringify(restored.cfi)})];
    })()`)
    assert.equal(anchors[1], anchors[0], 'restored reading anchor must match exactly')
    assert.ok(Number.isFinite(restored.fraction) && restored.fraction >= 0 && restored.fraction <= 1)
    // Exercise viewport overrides on the fresh document, isolated from touch emulation.
    if (userBook) await checkReaderIllustrations(devtools, true)
    assert.deepEqual(await devtools.evaluate('window.__cspViolations'), [])
    if (!userBook && args['--scroll'] === 'true') {
        await checkScrollPlates(devtools, waitFor)
        await checkTrace(devtools, waitFor)
        await checkReaderOpening(devtools, waitFor)
        assert.deepEqual(await devtools.evaluate('window.__cspViolations'), [])
    }
    assert.ok(!devtools.urls.some(url => /\.wasm(?:\?|$)/.test(url)), 'no WASM fallback should be requested')
    const unexpected = devtools.urls.filter(url => !['blob:', 'data:'].some(prefix => url.startsWith(prefix))
        && new URL(url).origin !== new URL(args['--url']).origin)
    assert.deepEqual([...new Set(unexpected.map(url => {
        const { protocol, host } = new URL(url)
        return protocol + '//' + host
    }))], [], 'all reader requests must stay local')
    assert.equal(devtools.urls.some(url => url.endsWith('/vendor/fflate.js')), mode !== 'native')
    console.log(JSON.stringify({ mode, backend: opened.decompression, title: opened.title, restoredFraction: restored.fraction, cspViolations: 0 }))
} finally {
    if (devtools) {
        await devtools.send('Browser.close', {}, null).catch(() => {})
        devtools.close()
    }
    if (browser && browser.exitCode === null) {
        await Promise.race([new Promise(resolve => browser.once('exit', resolve)), delay(3000)])
        if (browser.exitCode === null) browser.kill()
    }
    // This exact directory was created above for this browser test alone.
    assert.equal(dirname(resolve(profile)), resolve(tmpdir()))
    assert.ok(basename(profile).startsWith('e-viewer-reader-check-'))
    await rm(profile, { recursive: true, force: true, maxRetries: 15, retryDelay: 150 })
}
