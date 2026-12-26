import assert from 'node:assert/strict'
import { openPlates } from './library_reader_plate_checks.mjs'

// Runs in the real host page against an in-memory synthetic book.
async function inspect(open, cfi, fixed) {
    const body = document.body
    const masked = () => getComputedStyle(body).opacity === '0'
    const root = () => document.querySelector('#reader-scroll')
    const top = () => root()?.querySelector('iframe[data-section="3"]')
        ?.getBoundingClientRect().top
    const before = masked() && getComputedStyle(body).pointerEvents === 'none'
    const visible = []
    let done = false
    const watch = () => {
        if (!masked()) visible.push({ top: top(), opened: window.__readerMessages.some(m => m.type === 'opened') })
        if (!done) requestAnimationFrame(watch)
    }
    requestAnimationFrame(watch)
    await window.reader.apply({ background: '#121212', foreground: '#ffffff' })
    await open(true, false, true, cfi, fixed)
    done = true
    const messages = window.__readerMessages
    return {
        before, visible, after: !masked(), top: top(),
        fixed: messages.find(m => m.type === 'opened')?.fixedLayout,
        scroll: Boolean(root()),
        order: messages.map(m => m.type),
        restored: messages.filter(m => m.type === 'relocate').at(-1)?.cfi === cfi,
        violations: window.__cspViolations,
    }
}

export async function checkReaderOpening(devtools, waitFor) {
    const js = expression => devtools.evaluate(expression)
    const fresh = async () => {
        await js('window.__readerMessages = []')
        await devtools.send('Page.reload', { ignoreCache: true })
        await waitFor('opening test page', () =>
            js("window.__readerMessages?.some(m => m.type === 'ready')"))
    }
    const check = async (cfi = null, fixed = false) => {
        await fresh()
        const result = await js(`(${inspect.toString()})(${openPlates.toString()},${JSON.stringify(cfi)},${fixed})`)
        assert.ok(result.before && result.after)
        assert.equal(result.fixed, fixed)
        assert.equal(result.scroll, !fixed)
        assert.deepEqual(result.violations, [])
        assert.deepEqual(result.order.slice(0, 2), ['ready', 'opened'])
        assert.ok(result.order.slice(2).every(event => event === 'relocate'))
        assert.ok(result.visible.some(frame => !frame.opened), 'allow paint before Flutter uncovers')
        return result
    }
    await check()
    await js('window.reader.goTo(3)')
    await js(`(() => {
        const root = document.querySelector('#reader-scroll')
        root.scrollTo(0, root.querySelector('iframe[data-section="3"]').offsetTop + 1180)
    })()`)
    await waitFor('position past the opening illustration', () => js(`
        document.querySelector('iframe[data-section="3"]').getBoundingClientRect().top < -1000
        && window.__readerMessages.filter(m => m.type === 'relocate').length >= 3`))
    const saved = await js("window.__readerMessages.filter(m => m.type === 'relocate').at(-1).cfi")
    assert.ok(saved)
    const result = await check(saved)
    assert.ok(result.restored && result.top < -1000)
    assert.ok(result.visible.every(frame => Math.abs(frame.top - result.top) <= 1),
        'no visible frame at the chapter heading or illustration')
    await check('no-such-section.xhtml')
    await check(null, true)
    await fresh()
    assert.ok(await js(`(async () => {
        try { await window.reader.open(new File(['invalid'], 'broken.epub')) }
        catch { return getComputedStyle(document.body).opacity === '0'
            && window.__readerMessages.every(m => m.type === 'ready') }
        return false
    })()`))
}
