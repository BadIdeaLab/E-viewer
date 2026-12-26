// Host page for the EPUB reader. Runs inside the app's WebView and is driven
// from Dart through `window.reader`; everything it has to say goes back
// through the `ReaderBridge` channel as JSON.
import './compatibility.js'
import '../foliate/view.js'
import { configureZipDecompression } from './compression.js'
import { attachIllustrationMargins, attachReaderGestures } from './gestures.js'
import { markSingleImageDocument, singleImageCSS } from './illustrations.js'
import { ContinuousReader } from './continuous_reader.js'
import { ReaderTrace } from './reader_trace.js'
import { markProse, needsReflow, normalizeStyle, proseCSS } from './reader_style.js'

const post = message => window.ReaderBridge?.postMessage(JSON.stringify(message))

window.addEventListener('error', e =>
    post({ type: 'error', message: String(e.message) }))
window.addEventListener('unhandledrejection', e =>
    post({ type: 'error', message: String(e.reason?.message ?? e.reason) }))

const view = document.createElement('foliate-view')
document.body.append(view)

let settings = normalizeStyle({})

const getCSS = s => `
    @namespace epub "http://www.idpf.org/2007/ops";
    html {
        font-size: ${s.fontSize}% !important;
        color: var(--reader-ink) !important;
        background: var(--reader-paper) !important;
    }
    body {
        color: inherit !important;
        background: none !important;
    }
    a:any-link { color: inherit; text-decoration: underline; }
    ::selection { color: var(--reader-paper); background: var(--reader-ink); }
    p, li, blockquote, dd {
        line-height: ${s.lineHeight} !important;
    }
    img, svg, video {
        max-width: 100% !important;
        height: auto;
    }
    pre { white-space: pre-wrap !important; }
    aside[epub|type~="endnote"],
    aside[epub|type~="footnote"],
    aside[epub|type~="note"],
    aside[epub|type~="rearnote"] {
        display: none;
    }
    ${proseCSS(s)}
    ${singleImageCSS(s.flow)}
`

const applyPaged = () => {
    const renderer = view.renderer
    if (!renderer) return
    renderer.setAttribute('flow', settings.flow)
    // foliate has no "side margin" as such: in paginated mode the outer
    // padding is half the column gap, so the gap *is* the side margin on a
    // one-column phone layout.
    renderer.setAttribute('gap', `${settings.marginInline * 2}%`)
    renderer.setAttribute('margin', `${settings.marginBlock}px`)
    renderer.setAttribute('max-inline-size', '2000px')
    renderer.setAttribute('max-column-count', '1')
    if (settings.animated) renderer.setAttribute('animated', '')
    else renderer.removeAttribute('animated')
    if (!view.isFixedLayout) renderer.setStyles?.(getCSS(settings))
}

const showImage = src => {
    if (!src.startsWith('blob:') && !src.startsWith('data:image/')) return
    post({ type: 'image' })
    const dialog = document.createElement('dialog')
    dialog.style.cssText = 'position:fixed;inset:0;width:100vw;height:100vh;max-width:100vw;max-height:100vh;padding:0;border:0;background:#111;color:white;'
    const close = document.createElement('button')
    close.textContent = '×'
    close.setAttribute('aria-label', 'Close image')
    close.style.cssText = 'position:fixed;top:16px;right:16px;font-size:32px;z-index:1;'
    const viewport = document.createElement('div')
    viewport.style.cssText = 'width:100%;height:100%;overflow:auto;display:grid;place-items:center;'
    const image = document.createElement('img')
    image.src = src
    image.style.cssText = 'max-width:100%;max-height:100%;object-fit:contain;'
    let zoomed = false
    image.onclick = () => {
        zoomed = !zoomed
        image.style.maxWidth = zoomed ? 'none' : '100%'
        image.style.maxHeight = zoomed ? 'none' : '100%'
        image.style.width = zoomed ? '200%' : ''
        viewport.style.placeItems = zoomed ? 'start' : 'center'
    }
    viewport.append(image)
    dialog.append(viewport, close)
    close.onclick = () => dialog.close()
    dialog.onclose = () => dialog.remove()
    document.body.append(dialog)
    dialog.showModal()
}

const reportError = error => post({ type: 'error', message: String(error?.message ?? error) })
const getFlow = () => settings.flow
let trace
const onTap = () => {
    trace?.menu()
    post({ type: 'tap' })
}
const clearTrace = () => {
    trace?.clear()
    trace = null
}
attachIllustrationMargins(view, getFlow, onTap)
const paintDocument = doc => {
    const style = doc.documentElement.style
    style.setProperty('--reader-ink', settings.foreground, 'important')
    style.setProperty('--reader-paper', settings.background, 'important')
}
const attach = (doc, continuous) => {
    if (!view.isFixedLayout) {
        paintDocument(doc)
        markProse(doc)
    }
    attachReaderGestures(doc, {
        view,
        continuous,
        getFlow,
        onTap,
        onImage: showImage,
        onError: reportError,
    })
}
view.addEventListener('load', ({ detail: { doc } }) => {
    if (!view.isFixedLayout) markSingleImageDocument(doc)
    attach(doc, false)
})

// foliate re-emits the same location on every layout pass; the other side
// only cares when it actually moves.
let previewSession = null
let lastCFI = null
let atEnd = false
let opening = true
let initialPosition
const relocate = detail => {
    if (previewSession) return
    if (detail.cfi === lastCFI && atEnd === (detail.fraction === 1)) return
    lastCFI = detail.cfi
    atEnd = detail.fraction === 1
    const message = {
        type: 'relocate',
        cfi: detail.cfi ?? null,
        fraction: detail.fraction ?? 0,
        chapter: detail.tocItem?.label ?? null,
    }
    if (opening) initialPosition = message
    else post(message)
}

let scroll = null
let reusableBook
let ready = false
let vertical = false
let switching = Promise.resolve()
view.addEventListener('relocate', ({ detail }) => {
    if (!scroll) relocate(detail)
})

// Reuse foliate's book, TOC, CFI mapping and CSS resource transforms. The
// paginator is left empty while scrolling: no hidden fourth spine document.
const switchMode = async (target, initial = false) => {
    const continuous = settings.flow === 'scrolled' && !view.isFixedLayout && !vertical
    if (continuous) {
        if (!initial) {
            view.close()
            // Paginator.open registers a book-lifetime CSS transform. Do not
            // register it twice on the same resource loader.
            await view.open(reusableBook)
        }
        view.style.display = 'none'
        scroll = new ContinuousReader(view, {
            get trace() { return trace },
            css: getCSS, relocate, error: reportError,
            attach: doc => attach(doc, true),
            link: href => scroll.goTo(href).catch(reportError),
            vertical: (index, direct) => {
                if (vertical) return
                vertical = true
                const fallback = direct ? index : (scroll?.report() ?? lastCFI ?? target ?? index)
                enqueue(() => switchMode(fallback)).catch(reportError)
            },
        })
        scroll.apply(settings)
        await scroll.goTo(target ?? view.book.sections.findIndex(section => section.linear !== 'no'))
    } else {
        trace?.event('paged')
        if (scroll) {
            await scroll.destroy()
            scroll = null
        }
        view.style.display = ''
        applyPaged()
        if (typeof target === 'number') await view.goTo(target)
        else await view.init({ lastLocation: target ?? null })
    }
}

const enqueue = action => {
    const result = switching.then(action)
    switching = result.catch(() => {})
    return result
}

// Compare inside the serialized task, never against a draft still in the queue.
const setStyle = (next, session) => {
    const previous = settings
    const draft = normalizeStyle({ ...previous, ...next })
    const reflow = needsReflow(previous, draft)
    // Painting can update the active chapter's margins too. Sample the old
    // visible line once, before either the palette or the layout is applied.
    if (reflow && session && !session.anchored) {
        session.bookmark = scroll?.bookmark()
        session.cfi = session.bookmark?.cfi ?? lastCFI
        session.anchored = true
    }
    settings = draft
    const root = document.documentElement.style
    root.background = settings.background
    root.setProperty('--reader-paper', settings.background)
    if (!ready) return false
    if (previous.animated !== settings.animated && !scroll)
        view.renderer?.toggleAttribute('animated', settings.animated)
    if (!view.isFixedLayout && (previous.foreground !== settings.foreground ||
        previous.background !== settings.background)) {
        if (scroll) scroll.paint(settings, paintDocument)
        else for (const { doc } of view.renderer.getContents()) paintDocument(doc)
    }
    return reflow
}

const renderStyle = async anchor => {
    const continuous = settings.flow === 'scrolled' && !view.isFixedLayout && !vertical
    if (continuous !== Boolean(scroll)) await switchMode(anchor ?? scroll?.report() ?? lastCFI)
    else if (scroll) scroll.apply(settings)
    else applyPaged()
}

const apply = next => {
    if (!ready) {
        setStyle(next)
        return
    }
    return enqueue(async () => {
        if (setStyle(next)) await renderStyle()
    })
}

const nextFrame = () => new Promise(resolve => requestAnimationFrame(resolve))

// All drafts use the same pre-preview anchor. Drop obsolete queued updates,
// and never feed temporary layout positions back into saved reading progress.
const preview = (next, finish = false) => {
    if (!ready) return
    if (!previewSession) {
        previewSession = { revision: 0 }
    }
    const session = previewSession
    const revision = ++session.revision
    return enqueue(async () => {
        if (revision !== session.revision) return
        try {
            // Palette changes do not sample progress, resize, reload or navigate.
            if (!setStyle(next, session)) return
            // Finish an in-flight reflow even if a color-only draft supersedes it.
            await renderStyle(session.cfi)
            await nextFrame()
            if (view.isFixedLayout) return
            if (scroll) {
                if (session.bookmark) scroll.restore(session.bookmark)
            } else if (session.cfi) {
                const target = view.resolveNavigation(session.cfi)
                if (target) await view.renderer.goTo(target)
            }
            await nextFrame()
        } finally {
            if (finish && revision === session.revision) previewSession = null
        }
    })
}

const flattenTOC = (items, depth = 0) => (items ?? []).flatMap(item => [
    { label: item.label?.trim() ?? '', href: item.href ?? null, depth },
    ...flattenTOC(item.subitems, depth + 1),
])

window.reader = {
    stopTrace() {
        const summary = trace?.take()
        trace = null
        if (summary) post({ type: 'readerTrace', ...summary })
    },
    clearTrace,
    async open(url, lastLocation, record = false) {
        if (record === true && !ready && !document.hidden) trace = new ReaderTrace(Boolean(lastLocation))
        const started = performance.now()
        const decompression = await configureZipDecompression()
        await view.open(url)
        // Only hide the already-registered transform target. Keep methods
        // bound to the original book (e.g. media overlays use private fields).
        view.toggleAttribute('data-reflowable', !view.isFixedLayout)
        reusableBook = new Proxy(view.book, {
            get(book, key) {
                if (key === 'transformTarget') return null
                const value = book[key]
                return typeof value === 'function' ? value.bind(book) : value
            },
        })
        ready = true
        await enqueue(() => switchMode(lastLocation, true))
        // A vertical section can enqueue a switch to pagination during goTo.
        await switching
        // Reveal only the positioned document. Give it a paint opportunity
        // beneath the native cover before signalling Flutter, even without a CFI.
        await nextFrame()
        document.body.removeAttribute('data-opening')
        await nextFrame()
        const { book } = view
        const title = book.metadata?.title
        post({
            type: 'opened',
            title: typeof title === 'string' ? title : Object.values(title ?? {})[0] ?? '',
            toc: flattenTOC(book.toc),
            fixedLayout: view.isFixedLayout,
            sections: book.sections?.length ?? 0,
            elapsedMs: Math.round(performance.now() - started),
            decompression,
        })
        opening = false
        if (initialPosition) post(initialPosition)
        initialPosition = null
    },
    apply,
    preview,
    async finishPreview(next, request) {
        try {
            await preview(next, true)
            if (request != null) post({ type: 'previewFinished', request, ok: true })
        } catch (error) {
            if (request == null) throw error
            post({ type: 'previewFinished', request, ok: false })
        }
    },
    next: () => switching.then(() => scroll ? scroll.move(1) : view.next()),
    prev: () => switching.then(() => scroll ? scroll.move(-1) : view.prev()),
    goTo: target => switching.then(() => scroll
        ? scroll.goTo(target, { fromToc: typeof target === 'string' })
        : view.goTo(target)),
    goToFraction: fraction => switching.then(() => scroll ? scroll.goTo({ fraction }) : view.goToFraction(fraction)),
}

document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
        clearTrace()
        scroll?.report()
    }
})

post({
    type: 'ready',
    userAgent: navigator.userAgent,
})
