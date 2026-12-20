import assert from 'node:assert/strict'
import { setTimeout as delay } from 'node:timers/promises'

// Native CDP input produces the browser's actual pointer/touch/click sequence.
// Direct navigation below only positions the test away from chapter boundaries.
export const checkReaderGestures = async devtools => {
    await devtools.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 2 })
    const geometry = await devtools.evaluate('({ width: innerWidth, height: innerHeight })')
    const rtl = await devtools.evaluate("document.querySelector('foliate-view').book.dir === 'rtl'")
    const forwardX = geometry.width * (rtl ? 0.15 : 0.85)
    const backwardX = geometry.width - forwardX
    const y = geometry.height * 0.5
    const position = () => devtools.evaluate(`(() => {
        const view = document.querySelector('foliate-view');
        return { index: view.renderer.getContents()[0].index, page: view.renderer.page,
            pages: view.renderer.pages, cfi: view.lastLocation?.cfi, events: window.__gestureEvents };
    })()`)
    await devtools.evaluate(`(() => {
        window.__gestureEvents = [];
        const renderer = document.querySelector('foliate-view').renderer;
        renderer.addEventListener('relocate', event => window.__gestureEvents.push({
            reason: event.detail.reason, page: renderer.page, index: event.detail.index,
        }));
    })()`)
    const reset = async () => {
        await devtools.evaluate(`(async () => {
            const view = document.querySelector('foliate-view');
            view.renderer.getContents()[0]?.doc.getSelection()?.removeAllRanges();
            const index = view.book.sections.reduce((best, section, i, sections) =>
                section.linear !== 'no' && section.size > sections[best].size ? i : best, 0);
            await view.renderer.goTo({ index, anchor: 0.35 });
        })()`)
        await delay(450)
        await devtools.evaluate('window.__gestureEvents = []')
        const before = await position()
        assert.ok(before.page > 1 && before.page < before.pages - 3, 'fixture must have room to turn both ways')
        return before
    }
    const mouseClick = async (x, clickY = y) => {
        await devtools.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y: clickY })
        await devtools.send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y: clickY, button: 'left', buttons: 1, clickCount: 1 })
        await devtools.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y: clickY, button: 'left', buttons: 0, clickCount: 1 })
    }
    const touch = async (startX, endX = startX, duration = 40, touchY = y) => {
        await devtools.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: startX, y: touchY, id: 1 }] })
        if (endX !== startX) {
            for (let i = 1; i <= 8; i++) {
                await delay(20)
                await devtools.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: startX + (endX - startX) * i / 8, y: touchY, id: 1 }] })
            }
        } else await delay(duration)
        await devtools.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
    }
    const checkTurn = async (label, input, delta) => {
        const before = await reset()
        await input()
        await delay(650) // Both of the engine's 300 ms animations must finish.
        const after = await position()
        assert.equal(after.index, before.index, label)
        assert.equal(after.page, before.page + delta, `${label}: ${JSON.stringify({ before, after })}`)
        assert.notEqual(after.cfi, before.cfi, label)
    }
    await checkTurn('mouse forward tap', () => mouseClick(forwardX), 1)
    await checkTurn('mouse backward tap', () => mouseClick(backwardX), -1)
    await checkTurn('touch forward tap', () => touch(forwardX), 1)
    await checkTurn('touch backward tap', () => touch(backwardX), -1)
    await checkTurn('forward swipe', () => touch(forwardX, backwardX), 1)
    await checkTurn('backward swipe', () => touch(backwardX, forwardX), -1)

    const beforeCenter = await reset()
    await devtools.evaluate(`(() => {
        const doc = document.querySelector('foliate-view').renderer.getContents()[0].doc
        for (const type of ['touchstart', 'touchend', 'touchcancel', 'click']) {
            doc.defaultView.addEventListener(type, e => window.__gestureEvents.push({
                type, x: e.clientX ?? e.changedTouches[0]?.clientX, selection: doc.getSelection()?.type,
                target: e.target.tagName, scale: visualViewport.scale,
            }), { capture: true, passive: true, once: true })
        }
    })()`)
    const menus = await devtools.evaluate("window.__readerMessages.filter(message => message.type === 'tap').length")
    await touch(geometry.width * 0.5)
    await delay(650)
    const afterCenter = await position()
    const events = JSON.stringify(afterCenter.events)
    assert.equal(afterCenter.page, beforeCenter.page, 'center tap must not turn: ' + events)
    assert.equal(await devtools.evaluate("window.__readerMessages.filter(message => message.type === 'tap').length"), menus + 1,
        'center tap should show the menu: ' + events)

    const beforeRapid = await reset()
    await touch(forwardX); await touch(forwardX)
    await delay(650)
    const rapid = await position()
    assert.ok(rapid.page > beforeRapid.page && rapid.page <= beforeRapid.page + 2, 'rapid taps must not bounce or duplicate a turn')

    const beforeLongPress = await reset()
    await touch(forwardX, forwardX, 600)
    await delay(750)
    assert.equal((await position()).page, beforeLongPress.page, 'long press must not turn')

    const beforeSelection = await reset()
    await devtools.evaluate(`(() => {
        const doc = document.querySelector('foliate-view').renderer.getContents()[0].doc;
        const range = doc.createRange(); range.selectNodeContents(doc.querySelector('p'));
        doc.getSelection().removeAllRanges(); doc.getSelection().addRange(range);
    })()`)
    await touch(forwardX)
    await delay(750)
    assert.equal((await position()).page, beforeSelection.page, 'dismissing selected text must not turn')

    await reset()
    await devtools.evaluate(`(async () => {
        const view = document.querySelector('foliate-view');
        const index = view.renderer.getContents()[0].index;
        await view.renderer.goTo({ index, anchor: 1 });
    })()`)
    await delay(450)
    const boundary = await position()
    await touch(forwardX)
    await delay(750)
    assert.ok((await position()).index > boundary.index, 'edge tap must advance into the next chapter')
    await touch(backwardX)
    await delay(750)
    assert.equal((await position()).index, boundary.index, 'opposite edge tap must return across the chapter boundary')
    console.log(JSON.stringify({ gestures: 'passed', direction: rtl ? 'rtl' : 'ltr' }))
}
