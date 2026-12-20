import assert from 'node:assert/strict'
import { test } from 'node:test'
import { attachIllustrationMargins, attachReaderGestures, ReaderTouchTracker } from '../../assets/library_reader/gestures.js'

const finger = (screenX, screenY, identifier = 1) => ({ screenX, screenY, identifier })
const event = (touches, changedTouches, timeStamp) => ({ touches, changedTouches, timeStamp })
const begin = tracker => tracker.start(event([finger(100, 200)], [finger(100, 200)], 0))

test('a short stationary touch is a tap', () => {
    const tracker = new ReaderTouchTracker(); begin(tracker)
    assert.deepEqual(tracker.end(event([], [finger(100, 200)], 40)), { tap: true, multiple: false, dy: 0 })
})
test('small finger jitter is allowed but an excursion that returns still counts as a swipe', () => {
    const tracker = new ReaderTouchTracker(); begin(tracker)
    tracker.move(event([finger(105, 203)], [finger(105, 203)], 20))
    assert.equal(tracker.end(event([], [finger(103, 201)], 70)).tap, true)
    begin(tracker)
    tracker.move(event([finger(130, 200)], [finger(130, 200)], 20))
    tracker.move(event([finger(100, 200)], [finger(100, 200)], 40))
    assert.equal(tracker.end(event([], [finger(100, 200)], 70)).tap, false)
})
test('movement only present in touchend is detected', () => {
    const tracker = new ReaderTouchTracker(); begin(tracker)
    const result = tracker.end(event([], [finger(100, 100)], 100))
    assert.equal(result.tap, false); assert.equal(result.dy, 100)
})
test('long press and reversed timestamps are not taps', () => {
    const tracker = new ReaderTouchTracker(); begin(tracker)
    assert.equal(tracker.end(event([], [finger(100, 200)], 600)).tap, false)
    begin(tracker)
    assert.equal(tracker.end(event([], [finger(100, 200)], -1)).tap, false)
})
test('a multi-touch gesture stays non-tap until all fingers are released', () => {
    const tracker = new ReaderTouchTracker(); begin(tracker)
    tracker.start(event([finger(100, 200), finger(200, 200, 2)], [finger(200, 200, 2)], 20))
    assert.equal(tracker.end(event([finger(100, 200)], [finger(200, 200, 2)], 40)), null)
    const result = tracker.end(event([], [finger(100, 200)], 50))
    assert.equal(result.tap, false); assert.equal(result.multiple, true)
})
test('cancelled gestures cannot become a tap, and the next touch starts clean', () => {
    const tracker = new ReaderTouchTracker(); begin(tracker); tracker.cancel()
    assert.equal(tracker.end(event([], [finger(100, 200)], 40)), null)
    begin(tracker)
    assert.equal(tracker.end(event([], [finger(100, 200)], 40)).tap, true)
})
test('iframe-relative coordinate changes do not turn a stationary touch into a swipe', () => {
    const tracker = new ReaderTouchTracker()
    const start = { ...finger(100, 200), clientX: 500 }
    tracker.start(event([start], [start], 0))
    assert.equal(tracker.end(event([], [{ ...start, clientX: 1500 }], 40)).tap, true)
})

// The frame offset must not be added to clicks compared with an image rect
// inside the same chapter. Only the normal page-turn zones need that offset.
const illustration = () => {
    const actions = [], listeners = {}
    const style = { objectFit: 'contain', objectPosition: '50% 50%' }
    const doc = {
        addEventListener: (name, listener) => { listeners[name] = listener },
        getSelection: () => null,
        defaultView: { getComputedStyle: () => style,
            frameElement: { getBoundingClientRect: () => ({ left: -700, top: 50 }) } },
    }
    const rect = { left: 720, top: 20, width: 400, height: 900 }
    const image = {
        localName: 'img', ownerDocument: doc, currentSrc: 'blob:fixture',
        naturalWidth: 400, naturalHeight: 600, getBoundingClientRect: () => rect,
        closest: selector => selector === 'img, image' ? image : null,
    }
    attachReaderGestures(doc, {
        view: { renderer: {}, goLeft: () => actions.push('left'), goRight: () => actions.push('right') },
        getFlow: () => 'paginated', onTap: () => actions.push('menu'),
        onImage: src => actions.push(src), onError: assert.fail,
    })
    const click = (clientX, clientY, detail = 1) => listeners.click({ target: image, clientX, clientY, detail })
    return { actions, click, image, rect, style, listeners }
}

test('a single tap on either horizontal band opens the menu, not the image or a page turn', async () => {
    const { actions, click } = illustration()
    click(730, 70)
    click(920, 170)
    click(920, 470)
    click(1100, 769)
    click(1100, 860)
    await Promise.resolve()
    assert.deepEqual(actions, ['menu', 'blob:fixture', 'blob:fixture', 'blob:fixture', 'menu'])
})

test('rotation uses the current image rectangle and respects both side gaps', () => {
    const { actions, click, rect } = illustration()
    click(920, 470)
    Object.assign(rect, { left: 20, top: -50, width: 800, height: 600 })
    click(150, 100)
    click(420, 150)
    click(680, 150)
    assert.deepEqual(actions, ['blob:fixture', 'menu', 'blob:fixture', 'menu'])
})

test('image alignment and borders are accounted for without changing the layout', () => {
    const { actions, click, style } = illustration()
    style.objectPosition = '50% 100%'
    click(810, 200)
    click(810, 800)
    style.borderTopWidth = '20px'
    style.objectPosition = '50% 0%'
    click(810, 25)
    click(810, 42)
    assert.deepEqual(actions, ['menu', 'blob:fixture', 'menu', 'blob:fixture'])
})

test('activation without a pointer, unknown size, non-contain images and SVG keep existing behavior', () => {
    const { actions, click, image, style } = illustration()
    click(0, 0, 0)
    image.naturalWidth = 0
    click(880, 30)
    image.naturalWidth = 400
    style.objectFit = 'cover'
    click(880, 30)
    style.objectFit = 'contain'
    image.localName = 'image'
    click(880, 30)
    assert.deepEqual(actions, Array(4).fill('blob:fixture'))
})

test('a swipe ending over a gap cannot trigger a menu or image', () => {
    const { actions, listeners, click } = illustration()
    listeners.touchstart(event([finger(200, 100)], [], 0))
    listeners.touchend(event([], [finger(80, 100)], 90))
    click(800, 100)
    assert.deepEqual(actions, [])
})

test('outer margins only handle deliberate taps on the current paginated illustration', () => {
    const listeners = {}
    let taps = 0, marked = true, flow = 'paginated'
    const doc = {
        body: { hasAttribute: name => marked && name === 'data-reader-image-wrapper' },
        getSelection: () => null,
        defaultView: { frameElement: { getBoundingClientRect: () => ({ top: 40, bottom: 840 }) } },
    }
    const view = {
        renderer: { getContents: () => [{ doc }] },
        addEventListener: (name, listener) => { listeners[name] = listener },
    }
    attachIllustrationMargins(view, () => flow, () => taps++)
    const click = clientY => listeners.click({ clientY, detail: 1 })
    click(20)
    click(400)
    click(850)
    assert.equal(taps, 2)

    marked = false
    click(20)
    marked = true
    flow = 'scrolled'
    click(20)
    flow = 'paginated'
    view.isFixedLayout = true
    click(850)
    view.isFixedLayout = false
    listeners.touchstart(event([finger(200, 10)], [], 0))
    listeners.touchend(event([], [finger(80, 10)], 90))
    click(10)
    assert.equal(taps, 2)
    listeners.touchstart(event([finger(200, 10)], [], 150))
    listeners.touchend(event([], [finger(200, 10)], 190))
    click(10)
    assert.equal(taps, 3)
})

