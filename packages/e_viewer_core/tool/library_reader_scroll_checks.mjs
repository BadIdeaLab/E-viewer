import assert from 'node:assert/strict'
import { setTimeout as delay } from 'node:timers/promises'

export async function checkContinuousReader(devtools, userBook, reopen) {
    const js = expression => devtools.evaluate(expression)
    const index = userBook ? 19 : 0
    const root = "document.querySelector('#reader-scroll')"
    const latest = "window.__readerMessages.filter(m => m.type === 'relocate').at(-1)"
    const frame = i => `${root}.querySelector('iframe[data-section="${i}"]')`
    const wheel = deltaY => devtools.send('Input.dispatchMouseEvent', {
        type: 'mouseWheel', x: 320, y: 260, deltaX: 0, deltaY,
    })
    await js("window.reader.apply({flow:'scrolled'})")
    await js(`window.reader.goTo(${index})`)
    await delay(250)
    const inspect = () => js(`(() => {
        const root = ${root}, f = ${frame(index)}
        const local = root.scrollTop - f.offsetTop
        const paragraphs = Array.from(f.contentDocument.querySelectorAll('p'))
        const p = paragraphs.findIndex(p => p.getBoundingClientRect().bottom > local + 40)
        return { local, p, cfi: ${latest}.cfi, frames: root.querySelectorAll('iframe').length,
            next: ${frame(index + 1)}?.getBoundingClientRect().top }
    })()`)
    await js(`${root}.scrollTop = ${frame(index)}.offsetTop + 300`)
    await delay(350)
    const start = await inspect()
    for (let i = 0; i < 4; i++) {
        await wheel(180)
        await delay(40)
    }
    const before = await inspect()
    assert.ok(before.p > start.p, 'wheel moves down through text')
    await js(`${frame(index)}.contentDocument.body.style.paddingBottom = '40px'`)
    await delay(400)
    const after = await inspect()
    assert.ok(after.local >= before.local && after.p >= before.p, 'resize below must not revert to a stale anchor')
    await js("window.reader.apply({ fontSize: 120, marginInline: 8 })")
    await delay(200)
    const resized = await inspect()
    assert.ok(Math.abs(resized.p - after.p) <= 1, 'same paragraph after changing settings')
    await js("window.reader.apply({ fontSize: 100, marginInline: 6 })")
    await delay(200)
    const saved = await inspect()
    await reopen(saved.cfi)
    await delay(300)
    assert.equal((await inspect()).cfi, saved.cfi, 'reopen at the same text anchor')

    const height = await js('innerHeight')
    const moveToBoundary = async distance => {
        await js(`${root}.scrollTop = ${frame(index + 1)}.offsetTop - ${distance}`)
        await delay(250)
    }
    await moveToBoundary(height / 2)
    const boundary = await inspect()
    assert.ok(Math.abs(boundary.next - height / 2) < 2, 'both sides of the chapter break are visible')
    await wheel(height)
    await delay(450)
    assert.ok((await inspect()).next < 0, 'one wheel input crosses the boundary')
    await wheel(-height)
    await delay(450)
    assert.ok(Math.abs((await inspect()).next - boundary.next) < 2, 'reverse at the same screen location')

    await devtools.send('Emulation.setTouchEmulationEnabled', { enabled: true })
    const swipe = async direction => {
        const touch = (type, y) => devtools.send('Input.dispatchTouchEvent', {
            type, touchPoints: y ? [{ x: 320, y, id: 1 }] : [],
        })
        const startY = direction > 0 ? height * 0.88 : height * 0.12
        await touch('touchStart', startY)
        for (let n = 1; n <= 7; n++) {
            await touch('touchMove', startY - direction * height * 0.10 * n)
            await delay(14)
        }
        await touch('touchEnd')
        await delay(1350)
    }
    await moveToBoundary(height * 0.45)
    await swipe(1)
    assert.ok((await inspect()).next < 0, 'single upward swipe enters the next chapter')
    await moveToBoundary(-height * 0.35)
    await swipe(-1)
    assert.ok((await inspect()).next > 0, 'single downward swipe returns to the previous chapter')
    await devtools.send('Emulation.setTouchEmulationEnabled', { enabled: false })

    if (userBook) {
        await js(`(async () => {
            const book = document.querySelector('foliate-view').book
            const section = book.sections[6]
            const original = section.load
            section.load = async () => {
                section.load = original
                throw new Error('Simulated preload failure')
            }
            await window.reader.goTo(5)
        })()`)
        assert.ok(await js(`${frame(5)}.offsetHeight > 0 && Boolean(${root}.querySelector('button'))`),
            'failed neighbour must leave current section readable')
        await js(`${root}.querySelector('button').click()`)
        await delay(500)
        assert.ok(await js(`${frame(6)}?.offsetHeight > 0`), 'preload retry')
        await js(`(async () => {
            const section = document.querySelector('foliate-view').book.sections[10]
            const original = section.load
            section.load = async () => {
                section.load = original
                await new Promise(r => setTimeout(r, 100))
                return original()
            }
            const stale = window.reader.goTo(10)
            await new Promise(r => setTimeout(r, 20))
            await Promise.all([stale, window.reader.goTo(19)])
        })()`)
        assert.ok(await js(`${frame(19)}.offsetHeight > 0 && !${frame(10)}`), 'last navigation wins')
        const beforeResize = await inspect()
        await js(`${frame(18)}.contentDocument.body.style.paddingBottom = '100px'`)
        await delay(250)
        assert.equal((await inspect()).local, beforeResize.local, 'resizing earlier chapter must not move text')
        const blobCount = await js('window.__readerBlobs.size')
        for (const i of [4, 5, 6, 12, 19, 20, 21, 20, 19, 4, 6, 19]) {
            await js(`window.reader.goTo(${i})`)
            assert.ok(await js(`${root}.querySelectorAll('iframe').length <= 3`))
            assert.ok(await js(`Boolean(${frame(i)}?.offsetHeight)`))
        }
        assert.equal(await js('window.__readerBlobs.size'), blobCount, 'same window should own the same number of blobs')
        await js('window.reader.goTo(5)')
        await js(`${frame(5)}.contentDocument.querySelector('img').click()`)
        assert.ok(await js("Boolean(document.querySelector('dialog[open]'))"))
        await js("document.querySelector('dialog').close()")
        await js("window.reader.goTo(7)")
        await js(`${frame(7)}.contentDocument.querySelector('a[href]').click()`)
        await delay(500)
        assert.ok(await js(`!${frame(7)} || ${frame(7)}.getBoundingClientRect().top < -100 || ${frame(7)}.getBoundingClientRect().top > 100`), 'internal link navigates')
    } else {
        await js('window.reader.goTo(2)')
        const visible = () => js(`Array.from(${root}.querySelectorAll('iframe')).filter(frame => {
            const p = frame.contentDocument.querySelector('p')
            if (!p) return false
            const y = frame.getBoundingClientRect().top + p.getBoundingClientRect().top
            return y >= 0 && y < innerHeight
        }).map(frame => Number(frame.dataset.section))`)
        const seen = new Set(await visible())
        for (let n = 0; n < 5; n++) {
            await wheel(Math.round(height * 0.42))
            await delay(250)
            for (const i of await visible()) seen.add(i)
            assert.ok(await js(`${root}.querySelectorAll('iframe').length <= 3`))
        }
        assert.deepEqual([...seen], [2, 3, 4, 5], 'all short chapters must come into view in order')
        assert.equal(await js(`${latest}.fraction`), 1, 'last screen reports the end')
        for (let n = 0; n < 3; n++) {
            await wheel(-Math.round(height * 0.42))
            await delay(250)
        }
        assert.ok((await visible()).includes(2), 'reverse through consecutive short chapters')
    }
    await js("window.reader.goToFraction(0.5)")
    assert.ok(Math.abs(await js(`${latest}.fraction`) - 0.5) < 0.04)
    await js(`window.reader.goTo(${index})`)
    await js("window.reader.apply({ flow: 'paginated' })")
    assert.equal(await js(`Boolean(${root})`), false)
    assert.equal(await js("document.querySelector('foliate-view').renderer.getContents()[0].index"), index)
    assert.deepEqual(await js("window.__readerMessages.filter(m => m.type === 'error')"), [])
    console.log(JSON.stringify({ continuous: 'passed', userBook }))
}
