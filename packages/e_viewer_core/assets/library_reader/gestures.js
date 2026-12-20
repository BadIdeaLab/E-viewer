import { isImageGap } from './illustrations.js'

const TAP_DISTANCE = 12
const TAP_DURATION = 350
const CLICK_WINDOW = 700
const EDGE_SLACK = 4
const PULL_DISTANCE = 48

// Screen coordinates stay stable while the chapter iframe scrolls underneath.
export class ReaderTouchTracker {
    start(event) {
        if (this.current && event.touches.length > 1) {
            this.current.multiple = true
            return
        }
        const touch = event.touches[0]
        if (!touch) return
        this.current = { id: touch.identifier, x: touch.screenX, y: touch.screenY,
            started: event.timeStamp, moved: false, multiple: event.touches.length !== 1 }
    }
    move(event) {
        const state = this.current
        if (!state) return
        if (event.touches.length > 1) state.multiple = true
        const touch = Array.from(event.touches).find(touch => touch.identifier === state.id)
            ?? Array.from(event.changedTouches).find(touch => touch.identifier === state.id)
        if (touch && Math.hypot(touch.screenX - state.x, touch.screenY - state.y) > TAP_DISTANCE) state.moved = true
    }
    end(event) {
        this.move(event)
        const state = this.current
        if (!state) return null
        if (event.touches.length) { state.multiple = true; return null }
        this.current = null
        const touch = Array.from(event.changedTouches).find(touch => touch.identifier === state.id)
        const elapsed = event.timeStamp - state.started
        return { tap: Boolean(touch) && !state.moved && !state.multiple && elapsed >= 0 && elapsed <= TAP_DURATION,
            multiple: state.multiple, dy: state.y - (touch?.screenY ?? state.y) }
    }
    cancel() { this.current = null }
}

// The paginator owns the top and bottom margins outside the chapter iframe.
// Chapter clicks do not bubble to this element. Listen once per reader, not
// once per chapter, and never intercept the paginator's own swipe handling.
export const attachIllustrationMargins = (view, getFlow, onTap) => {
    const tracker = new ReaderTouchTracker()
    const options = { capture: true, passive: true }
    let suppressUntil = 0
    view.addEventListener('touchstart', event => {
        tracker.start(event)
        suppressUntil = 0
    }, options)
    view.addEventListener('touchmove', event => tracker.move(event), options)
    view.addEventListener('touchend', event => {
        const gesture = tracker.end(event)
        if (gesture && !gesture.tap) suppressUntil = performance.now() + CLICK_WINDOW
    }, options)
    view.addEventListener('touchcancel', () => {
        tracker.cancel()
        suppressUntil = performance.now() + CLICK_WINDOW
    }, options)
    view.addEventListener('click', event => {
        if (getFlow() !== 'paginated' || view.isFixedLayout || !event.detail) return
        if (performance.now() < suppressUntil && event.sourceCapabilities?.firesTouchEvents !== false) return
        if (globalThis.visualViewport && globalThis.visualViewport.scale !== 1) return
        const doc = view.renderer?.getContents?.()[0]?.doc
        if (!doc?.body?.hasAttribute('data-reader-image-wrapper') || doc.getSelection()?.type === 'Range') return
        const frame = doc.defaultView.frameElement?.getBoundingClientRect()
        if (frame && (event.clientY < frame.top || event.clientY >= frame.bottom)) onTap()
    })
}

export const attachReaderGestures = (doc, { view, getFlow, onTap, onImage, onError, continuous = false }) => {
    const tracker = new ReaderTouchTracker()
    let lastTouch = null
    let atEnd = false
    let atStart = false
    let selectionAtPointerDown = false
    const run = action => Promise.resolve().then(action).catch(onError)
    const touchOptions = { capture: true, passive: true }
    doc.addEventListener('submit', event => event.preventDefault())
    doc.addEventListener('pointerdown', () => {
        selectionAtPointerDown = doc.getSelection()?.type === 'Range'
    }, true)
    doc.addEventListener('touchstart', event => {
        tracker.start(event)
        lastTouch = null
        if (continuous) return
        const renderer = view.renderer
        atEnd = renderer.viewSize - renderer.end <= EDGE_SLACK
        atStart = renderer.start <= EDGE_SLACK
    }, touchOptions)
    doc.addEventListener('touchmove', event => tracker.move(event), touchOptions)
    doc.addEventListener('touchcancel', () => {
        tracker.cancel()
        lastTouch = { tap: false, ended: performance.now() }
    }, touchOptions)
    doc.addEventListener('touchend', event => {
        const gesture = tracker.end(event)
        if (!gesture) return
        lastTouch = { tap: gesture.tap, ended: performance.now() }
        if (getFlow() === 'paginated' && gesture.tap && globalThis.visualViewport?.scale === 1) {
            // foliate schedules snap() even for an unmoved finger. On Android
            // that snap can finish after click's page animation and undo it.
            // Stop only this tap's touchend; retain the native click/defaults.
            event.stopImmediatePropagation()
        } else if (!continuous && getFlow() === 'scrolled' && !gesture.multiple) {
            if (atEnd && gesture.dy > PULL_DISTANCE) run(() => view.renderer.next())
            else if (atStart && gesture.dy < -PULL_DISTANCE) run(() => view.renderer.prev())
        }
    }, touchOptions)

    doc.addEventListener('click', event => {
        const touch = lastTouch
        lastTouch = null
        const wasSelecting = selectionAtPointerDown
        selectionAtPointerDown = false
        // Swipes and long presses can produce a compatibility click. A new
        // touchstart clears this state, so a deliberate next tap still works.
        if (touch && !touch.tap && performance.now() - touch.ended < CLICK_WINDOW
            && event.detail !== 0 && event.sourceCapabilities?.firesTouchEvents !== false) return
        if (event.target.closest?.('a[href], button, input, textarea, select, [contenteditable]')) return
        if (wasSelecting || doc.getSelection()?.type === 'Range') return
        if (globalThis.visualViewport && globalThis.visualViewport.scale !== 1) return
        const image = event.target.closest?.('img, image')
        if (image) {
            if (isImageGap(image, event)) return onTap()
            const source = image.currentSrc || image.src || image.href?.baseVal
            if (source) onImage(source)
            return
        }
        // The paginator can cap the image height below the wrapper height.
        if (getFlow() === 'paginated' && doc.body?.hasAttribute('data-reader-image-wrapper')) {
            const rect = doc.querySelector('img[data-reader-single-image]')?.getBoundingClientRect()
            if (rect && (event.clientY < rect.top || event.clientY >= rect.bottom)) return onTap()
        }
        const frame = doc.defaultView.frameElement
        const x = event.clientX + (frame?.getBoundingClientRect().left ?? 0)
        const ratio = x / globalThis.innerWidth
        if (getFlow() === 'paginated' && ratio < 0.3) run(() => view.goLeft())
        else if (getFlow() === 'paginated' && ratio > 0.7) run(() => view.goRight())
        else onTap()
    })
}
