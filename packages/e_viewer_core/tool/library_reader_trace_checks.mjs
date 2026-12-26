import assert from 'node:assert/strict'
import { openPlates } from './library_reader_plate_checks.mjs'

// Fresh, synthetic documents only. The production recorder must not supply
// any positioning input: compare the same action with and without consent.
async function observe(route, stress, pause) {
    const root = document.querySelector('#reader-scroll')
    const toc = window.__readerMessages.find(m => m.type === 'opened').toc
    const frame = i => root.querySelector(`iframe[data-section="${i}"]`)
    const next = () => new Promise(resolve => requestAnimationFrame(resolve))
    const until = async check => {
        const start = performance.now()
        while (!check()) {
            if (performance.now() - start > 2500) throw Error('Timed out in trace check')
            await next()
        }
    }
    const jump = i => window.reader.goTo(toc[i].href)
    const live = i => frame(i)?.style.visibility === 'visible'
    if (route === 'natural' || route.startsWith('warm')) await jump(2)
    if (route === 'another') await jump(5)
    if (route === 'natural') {
        root.scrollTo(0, frame(3).offsetTop)
        await until(() => live(4))
    } else if (route !== 'resume') await jump(3)
    if (route.endsWith('Repeat')) await jump(3)
    if (pause) await new Promise(resolve => setTimeout(resolve, pause))
    const target = frame(3)
    const chapter = document.querySelector('foliate-view').book.sections[1]
    const load = chapter.load
    if (stress === 'delay' || stress === 'retry') {
        chapter.load = async function () {
            chapter.load = load
            if (stress === 'retry') throw Error('Synthetic failure; private message')
            await new Promise(resolve => setTimeout(resolve, 170))
            return load.call(this)
        }
    }
    const y = target.offsetTop - 120
    const doc = target.contentDocument
    const touch = (type, y) => doc.dispatchEvent(new TouchEvent(type, {
        touches: y ? [new Touch({ identifier: 1, target: doc.body, clientX: 50, clientY: y })] : [],
    }))
    touch('touchstart', 100)
    touch('touchmove', 200)
    root.scrollTo(0, y)
    if (stress === 'retry') {
        await until(() => root.querySelector('button'))
        root.querySelector('button').click()
    }
    if (!pause) touch('touchend')
    await until(() => live(1))
    if (stress === 'height') {
        const body = frame(2).contentDocument.body
        const old = frame(2).offsetHeight
        body.style.paddingTop = '320px'
        await until(() => frame(2).offsetHeight > old)
    }
    if (pause) touch('touchend')
    for (let i = 0; i < 4; i++) await next()
    const reports = () => window.__readerMessages.filter(m => m.type === 'readerTrace')
    const before = reports().length
    if (stress === 'clear') window.reader.clearTrace()
    window.reader.stopTrace()
    window.reader.stopTrace()
    return {
        before, reports: reports(), top: target.getBoundingClientRect().top,
        count: root.querySelectorAll('iframe').length,
        errors: window.__readerMessages.filter(m => m.type === 'error').length,
    }
}

export async function checkTrace(devtools, waitFor) {
    const js = s => devtools.evaluate(s)
    const open = async (record, picture, cfi = null) => {
        await js('window.__readerMessages=[]')
        await devtools.send('Page.reload', { ignoreCache: true })
        await waitFor('trace reader', () => js("window.__readerMessages?.some(m => m.type === 'ready')"))
        await js(`(${openPlates.toString()})(true, ${record}, ${picture}, ${JSON.stringify(cfi)})`)
    }
    for (const picture of [false, true]) {
        await open(false, picture)
        await js("window.reader.goTo(window.__readerMessages.find(m=>m.type==='opened').toc[3].href)")
        const cfi = await js("window.__readerMessages.filter(m=>m.type==='relocate').at(-1).cfi")
        assert.ok(cfi)
        const cases = ['resume','direct','directRepeat','warm','warmRepeat','natural','another']
            .map(route => [route, 'none'])
        for (const stress of ['delay','retry','height','clear']) cases.push(['direct', stress])
        for (const [route, stress] of cases) {
            let expected
            for (const record of [false, true]) {
                await open(record, picture, route === 'resume' ? cfi : null)
                const result = await js(`(${observe.toString()})('${route}','${stress}',${picture ? 120 : 0})`)
                const { reports, top, count, errors, before } = result
                assert.equal(errors, 0)
                assert.equal(before, 0)
                assert.equal(count, 3)
                if (!record) expected = top
                assert.ok(Math.abs(top - expected) <= 1, 'recording changed the anchor')
                if (!record || stress === 'clear') {
                    assert.deepEqual(reports, [])
                    continue
                }
                assert.equal(reports.length, 1)
                const report = reports[0]
                assert.ok(JSON.stringify(report).length <= 65536)
                assert.doesNotMatch(JSON.stringify(report), /epubcfi|secret|private|chapter |xhtml|blob:|\.epub/i)
                const rows = report.rows
                const has = event => rows.some(row => row[1] === event)
                assert.equal(report.opening[0][1], route === 'resume' ? 'resume' : 'open')
                const anchor = picture ? 'imageStart' : 'lineStart'
                for (const name of ['down','move','up','show','land','measure','evict',anchor])
                    assert.ok(has(name), route + ': missing ' + name)
                if (route.endsWith('Repeat')) assert.ok(has('repeat'))
                if (route === 'another') assert.ok(has('another'))
                if (stress === 'height') assert.ok(has('remeasure'))
                if (stress === 'retry') assert.ok(has('failed') && has('retry'))
                if (route.startsWith('warm') || route === 'natural') assert.ok(!has('insert'))
                else {
                    assert.ok(has('insert'), route)
                    const id = rows.find(row => row[1] === 'insert')[5]
                    for (const name of ['write','read1','read2'])
                        assert.ok(rows.some(row => row[1] === name && row[5] === id))
                }
            }
        }
    }
}
