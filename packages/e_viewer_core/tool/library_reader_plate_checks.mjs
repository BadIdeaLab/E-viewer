import assert from 'node:assert/strict'

// Executed only on a fresh browser test page; no personal EPUB or disk fixture.
export async function openPlates(textOnly = false, record = false, picture = false, cfi = null, fixed = false) {
    const { zipSync, strToU8 } = await import(new URL('./vendor/fflate.js', location.href))
    const files = { mimetype: strToU8('application/epub+zip') }
    const add = (path, text) => { files[path] = strToU8(text) }
    add('META-INF/container.xml', `<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
        <rootfiles><rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>`)
    const pictures = [880, 1759, 1759, 1988, 880, 1800, 650, 1700].map((h, i) => {
        add(`p${i}.svg`, `<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="${h}">
            <rect width="100%" height="100%" fill="hsl(${i * 43},70%,55%)"/>
            <text x="120" y="180" font-size="120">${i}</text></svg>`)
        return `<img style="display:block" src="p${i}.svg"/>`
    })
    const text = '<p>Test paragraph</p>'.repeat(50)
    const sections = textOnly ? Array(8).fill(text) : [pictures.join(''), text, ...pictures, text]
    if (picture) sections[3] = pictures[1] + text
    add('nav.xhtml', `<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
        <head><title>Contents</title></head><body><nav epub:type="toc"><ol>
        ${sections.map((_, i) => `<li><a href="s${i}.xhtml">Chapter ${i + 1}</a></li>`).join('')}
        </ol></nav></body></html>`)
    sections.forEach((body, i) => add(`s${i}.xhtml`,
        `<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Test</title>${fixed ? '<meta name="viewport" content="width=400,height=780"/>' : ''}</head><body>${body}</body></html>`))
    add('book.opf', `<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
        <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:identifier id="id">test</dc:identifier><dc:title>Test</dc:title><dc:language>en</dc:language>
            ${fixed ? '<meta property="rendition:layout">pre-paginated</meta>' : ''}
        </metadata><manifest>
            <item id="toc" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
            ${pictures.map((_, i) => `<item id="p${i}" href="p${i}.svg" media-type="image/svg+xml"/>`).join('')}
            ${sections.map((_, i) => `<item id="s${i}" href="s${i}.xhtml" media-type="application/xhtml+xml"/>`).join('')}
        </manifest><spine>${sections.map((_, i) => `<itemref idref="s${i}"${textOnly && i === 6 ? ' linear="no"' : ''}/>`).join('')}</spine></package>`)
    await window.reader.apply({ flow: 'scrolled', marginBlock: 56, marginInline: 4 })
    await window.reader.open(new File([zipSync(files)], 'plates.epub'), cfi, record)
}

async function traverse() {
    const root = document.querySelector('#reader-scroll')
    const frame = i => root.querySelector(`iframe[data-section="${i}"]`)
    const frames = () => [...root.querySelectorAll('iframe')]
    const loaded = i => frame(i)?.style.visibility === 'visible'
    const next = () => new Promise(resolve => requestAnimationFrame(resolve))
    const until = async (check, label) => {
        const start = performance.now()
        while (!check()) {
            if (performance.now() - start > 2400) throw Error('Timed out: ' + label)
            await next()
        }
    }
    const top = f => f.getBoundingClientRect().top
    const screenY = f => top(f) + f.contentDocument.querySelector('img').getBoundingClientRect().top
    const move = (f, offset) => root.scrollTo(0, f.offsetTop + offset)
    const sections = document.querySelector('foliate-view').book.sections
    const starts = []
    const load = sections[4].load
    sections[4].load = async function () {
        starts.push(frames().map(f => +f.dataset.section))
        await new Promise(resolve => setTimeout(resolve, 100))
        return load.call(this)
    }
    const results = { starts, writes: [], maxFrames: 0, maxDrift: 0 }
    const observer = new MutationObserver(() => {
        results.maxFrames = Math.max(results.maxFrames, frames().length)
    })
    observer.observe(root, { childList: true, subtree: true })
    await window.reader.goTo(1)
    move(frame(2), -root.clientHeight / 3)
    await until(() => loaded(3), 'second plate before entering first')
    move(frame(2), -32)
    await next()
    await next()
    const descriptor = Object.getOwnPropertyDescriptor(Element.prototype, 'scrollTop')
    Object.defineProperty(root, 'scrollTop', {
        configurable: true,
        get: descriptor.get,
        set(y) {
            results.writes.push(y)
            descriptor.set.call(this, y)
        },
    })
    const cross = async (i, direction) => {
        const current = frame(i)
        move(current, direction > 0 ? 2 : current.offsetHeight - root.clientHeight - 2)
        const initial = screenY(current)
        const check = () => {
            results.maxDrift = Math.max(results.maxDrift, Math.abs(screenY(current) - initial))
            return loaded(i + direction)
        }
        await next()
        await next()
        await until(check, 'plate ' + (i + direction))
        check()
    }
    for (let pass = 0; pass < 3; pass++) {
        for (let i = 2; i <= 9; i++) {
            await cross(i, 1)
            if (i < 9) await until(() => loaded(i + 2), 'look ahead from ' + i)
        }
        for (let i = 9; i >= 2; i--) await cross(i, -1)
    }
    sections[4].load = load
    // Fast seek into an unmounted slot, then reverse. Loading must not
    // pull the view back, and the surrounding slots must retain their height.
    const slot = i => root.querySelector(`[data-slot="${i}"]`)
    const seek = async i => {
        move(slot(i), 3)
        await until(() => loaded(i), 'rehydrate ' + i)
        return top(frame(i))
    }
    results.jumps = [await seek(8), await seek(2)]
    await until(() => loaded(1) && loaded(3), 'back at the first plate')
    results.slots = root.querySelectorAll('[data-slot]').length
    delete root.scrollTop
    results.counts = []
    for (let i = 0; i < 2; i++) {
        await window.reader.goTo(1)
        await next()
        results.counts.push(window.__readerBlobs.size)
        await window.reader.goTo(8)
        await next()
    }

    // Block one preparation. A newer navigation must release its resource,
    // finish at the target and remove any old placeholders.
    let release
    const original = sections[5].load
    sections[5].load = async function () {
        await new Promise(resolve => { release = resolve })
        return original.call(this)
    }
    const stale = window.reader.goTo(5)
    await until(() => !!release, 'old navigation')
    const fresh = window.reader.goTo(1)
    release()
    await Promise.all([stale, fresh])
    sections[5].load = original
    results.fresh = loaded(1) && !slot(5) && Math.abs(top(frame(1))) <= 2
    results.counts.push(window.__readerBlobs.size)

    const retryLoad = sections[3].load
    sections[3].load = async () => {
        sections[3].load = retryLoad
        throw Error('Synthetic failed preload')
    }
    move(frame(2), -100)
    await until(() => root.querySelector('button'), 'retry offered')
    const before = screenY(frame(2))
    root.querySelector('button').click()
    await until(() => loaded(3), 'retry completes')
    results.retryDrift = Math.abs(screenY(frame(2)) - before)

    // A long chapter containing the same eight images is the control.
    await window.reader.goTo(0)
    const gallery = frame(0)
    const images = [...gallery.contentDocument.querySelectorAll('img')]
    results.sameChapter = []
    for (let pass = 0; pass < 3; pass++) {
        for (const image of [...images, ...images.slice().reverse()]) {
            move(gallery, image.getBoundingClientRect().top - 56)
            await next()
            results.sameChapter.push(Math.round(top(gallery) + image.getBoundingClientRect().top))
        }
    }
    const rect = () => images[2].getBoundingClientRect()
    move(gallery, rect().top + rect().height * 0.3)
    await next()
    await next()
    const imageOffset = () => top(gallery) + rect().top + rect().height * 0.3
    const startOffset = imageOffset()
    await window.reader.preview({ foreground: '#eeeeee', background: '#111111' })
    results.imagePaint = Math.abs(imageOffset() - startOffset)
    await window.reader.finishPreview({ foreground: '#1c1c1e', background: '#ffffff' })
    results.imageUndo = Math.abs(imageOffset() - startOffset)
    await window.reader.preview({ marginInline: 18, marginBlock: 32, paragraphSpacing: 1.8 })
    results.imagePreview = Math.abs(imageOffset() - startOffset)
    await window.reader.finishPreview({ marginInline: 4, marginBlock: 56, paragraphSpacing: null })
    results.imageCancel = Math.abs(imageOffset() - startOffset)
    await window.reader.goTo(3)
    const anchor = screenY(frame(3))
    await window.reader.apply({ fontSize: 125, marginInline: 6 })
    await next()
    results.reflow = Math.abs(screenY(frame(3)) - anchor)
    results.opened = window.__readerMessages.filter(m => m.type === 'opened').length
    observer.disconnect()
    return results
}

// Chromium clamps scrollTop. Model WebKit's transient top overshoot only
// while a new section mounts; measure movement from the actual chapter DOM.
async function checkReverseBoundary() {
    const root = document.querySelector('#reader-scroll')
    const toc = window.__readerMessages.find(m => m.type === 'opened').toc
    const jump = index => window.reader.goTo(toc[index].href)
    const frame = i => root.querySelector(`iframe[data-section="${i}"]`)
    const live = () => [...root.querySelectorAll('iframe')]
        .filter(f => f.style.visibility === 'visible').map(f => +f.dataset.section)
    const next = () => new Promise(resolve => requestAnimationFrame(resolve))
    const sections = document.querySelector('foliate-view').book.sections
    const descriptor = Object.getOwnPropertyDescriptor(Element.prototype, 'scrollTop')
    const first = live()
    const order = []
    const loads = sections.map(s => s.load)
    for (const [index, section] of sections.entries()) {
        section.load = function () {
            order.push(index)
            return loads[index].call(this)
        }
    }
    try {
        await jump(3)
    } finally {
        for (const [index, section] of sections.entries()) section.load = loads[index]
    }
    const middle = live()
    await jump(7)
    const last = live()
    const offsets = []
    for (const y of [0, -1, -40, 100]) {
        await jump(0)
        await jump(3)
        await next()
        const previous = frame(2)
        const line = previous.contentDocument.querySelectorAll('p')[4]
        const screenY = () => previous.getBoundingClientRect().top + line.getBoundingClientRect().top
        root.scrollTo(0, Math.max(y, 0))
        const before = screenY()
        const writes = []
        Object.defineProperty(root, 'scrollTop', {
            configurable: true,
            get() { return descriptor.get.call(this) || y },
            set(value) {
                writes.push(value)
                descriptor.set.call(this, value)
            },
        })
        try {
            const start = performance.now()
            while (frame(1)?.style.visibility !== 'visible') {
                if (performance.now() - start > 2400) throw Error('Missing earlier chapter')
                await next()
            }
        } finally {
            delete root.scrollTop
        }
        await next()
        await next()
        offsets.push({ y, drift: screenY() - before, writes, height: frame(1).offsetHeight,
            sameChapter: previous === frame(2), active: live() })
    }
    return { first, order, middle, last, offsets }
}

// Navigate through the public TOC bridge, then expose the preceding section's tail.
// The next document to mount is two sections before the destination.
async function checkTocReturn() {
    const root = document.querySelector('#reader-scroll')
    const toc = window.__readerMessages.find(m => m.type === 'opened').toc
    const jump = i => window.reader.goTo(toc[i].href)
    const frame = i => root.querySelector(`iframe[data-section="${i}"]`)
    const slot = i => root.querySelector(`[data-slot="${i}"]`)
    const next = () => new Promise(resolve => requestAnimationFrame(resolve))
    const until = async predicate => {
        const start = performance.now()
        while (!predicate()) {
            if (performance.now() - start > 2400) throw Error('TOC neighbour did not mount')
            await next()
        }
    }
    const mounted = i => frame(i)?.style.visibility === 'visible'
    const descriptor = Object.getOwnPropertyDescriptor(Element.prototype, 'scrollTop')
    const cases = []
    const crossForward = async () => {
        root.scrollTo(0, frame(3).offsetTop + 120)
        await until(() => mounted(4))
    }
    for (const mode of ['jump', 'reselect', 'remeasure']) {
        await jump(2)
        const extra = mode === 'remeasure' ? 80 : 0
        const height = frame(1).offsetHeight + extra
        if (extra) {
            // Reopening the document drops this temporary change.
            frame(1).contentDocument.body.style.paddingBottom = extra + 'px'
            await until(() => frame(1).offsetHeight === height)
        }
        if (mode === 'reselect') {
            // Natural crossing unloads section 1, but leaves its measured slot.
            await crossForward()
            await window.reader.apply({ background: '#121212', foreground: '#eeeeee' })
        }
        await jump(3)
        const target = frame(3)
        const reserved = slot(1)?.offsetHeight ?? 0
        const extraFrame = Boolean(frame(1))
        const writes = []
        Object.defineProperty(root, 'scrollTop', {
            configurable: true,
            get: descriptor.get,
            set(value) {
                writes.push(value - descriptor.get.call(this))
                descriptor.set.call(this, value)
            },
        })
        try {
            root.scrollTo(0, target.offsetTop - 120)
            await until(() => mounted(1))
            await next()
            await next()
            cases.push({ mode, height, extra, reserved, extraFrame, writes,
                top: target.getBoundingClientRect().top,
                count: root.querySelectorAll('iframe').length })
        } finally {
            delete root.scrollTop
        }
        // Continue across the next boundary. There is no reserve for section 0.
        const previous = frame(2)
        root.scrollTo(0, previous.offsetTop - 120)
        await until(() => mounted(0))
        await next()
        cases.at(-1).secondTop = previous.getBoundingClientRect().top
    }
    // Reflow invalidates both previously detached and already reserved slots.
    await jump(2)
    await crossForward()
    await window.reader.apply({ fontSize: 125 })
    await jump(3)
    const stale = slot(1)?.offsetHeight ?? 0
    await jump(2)
    await jump(3)
    const beforeResize = slot(1)?.offsetHeight ?? 0
    root.style.bottom = '80px'
    await next()
    await next()
    const afterResize = slot(1)?.offsetHeight ?? 0
    return { cases, stale, beforeResize, afterResize }
}

export async function checkScrollPlates(devtools, waitFor) {
    await devtools.send('Emulation.setDeviceMetricsOverride', {
        width: 402, height: 780, deviceScaleFactor: 1, mobile: true,
    })
    await devtools.evaluate('window.__readerMessages = []')
    await devtools.send('Page.reload', { ignoreCache: true })
    await waitFor('test reader', () => devtools.evaluate(
        "window.__readerMessages?.some(m => m.type === 'ready')"))
    const run = f => devtools.evaluate(`(${f.toString()})()`)
    await run(openPlates)
    const result = await run(traverse)
    assert.deepEqual(result.writes, [], 'equal-height recycling must not drive native scrolling')
    assert.ok(result.maxDrift <= 2, 'the visible image keeps its screen position')
    assert.ok(result.maxFrames <= 3 && result.maxFrames > 0)
    assert.deepEqual(result.jumps, [-3, -3])
    assert.equal(result.slots, 11)
    assert.equal(new Set(result.counts).size, 1, 'same window releases stale resources')
    assert.ok(result.fresh)
    assert.ok(result.retryDrift <= 2 && result.reflow <= 2)
    assert.equal(result.sameChapter.length, 48)
    assert.ok(result.sameChapter.every(y => Math.abs(y - 56) <= 2))
    assert.equal(result.imagePaint, 0)
    assert.equal(result.imageUndo, 0)
    assert.ok(result.imagePreview <= 2, 'relative image preview drift: ' + result.imagePreview)
    assert.ok(result.imageCancel <= 2, 'relative image cancel drift: ' + result.imageCancel)
    assert.equal(result.opened, 1)
    assert.deepEqual(result.starts[0], [1, 2, 3], 'begin preparing before the introduction leaves')
    assert.deepEqual(await devtools.evaluate("window.__readerMessages.filter(m => m.type === 'error')"), [])

    await devtools.evaluate('window.__readerMessages = []')
    await devtools.send('Page.reload', { ignoreCache: true })
    await waitFor('text reader', () => devtools.evaluate(
        "window.__readerMessages?.some(m => m.type === 'ready')"))
    await devtools.evaluate(`(${openPlates.toString()})(true)`)
    const reverse = await run(checkReverseBoundary)
    assert.deepEqual(reverse.first, [0, 1])
    assert.deepEqual(reverse.order, [3, 4, 2], 'load the target, next and previous via the TOC')
    assert.deepEqual(reverse.middle, [2, 3, 4])
    assert.deepEqual(reverse.last, [5, 7], 'skip a non-linear neighbour and never wrap')
    for (const result of reverse.offsets) {
        assert.ok(result.sameChapter && result.height > 0)
        assert.deepEqual(result.active, [1, 2, 3])
        assert.ok(Math.abs(result.drift) <= 1, 'visible text drift: ' + JSON.stringify(result))
        assert.deepEqual(result.writes, [Math.max(0, result.y) + result.height])
    }
    const toc = await run(checkTocReturn)
    assert.equal(toc.stale, 0, 'a TOC jump must not revive a pre-reflow height')
    assert.ok(toc.beforeResize > 0 && toc.afterResize === 0, 'invalidate the reserve on resize')
    for (const result of toc.cases) {
        assert.deepEqual(result.writes, result.extra ? [-result.extra] : [],
            'TOC return should only compensate the measured difference: ' + JSON.stringify(result))
        assert.ok(result.height > 0 && result.reserved === result.height)
        assert.ok(!result.extraFrame && result.count === 3)
        assert.ok(Math.abs(result.top - 120) <= 1)
        assert.ok(Math.abs(result.secondTop - 120) <= 1, 'second reverse crossing lost its anchor')
    }
    assert.deepEqual(await devtools.evaluate("window.__readerMessages.filter(m => m.type === 'error')"), [])
}
