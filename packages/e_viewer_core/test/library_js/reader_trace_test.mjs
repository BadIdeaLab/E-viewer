import assert from 'node:assert/strict'
import test from 'node:test'
import { ReaderTrace, TraceBuffer } from '../../assets/library_reader/reader_trace.js'

test('bounded timeline expires without losing the independent opening', () => {
    let ms = 100
    const trace = new TraceBuffer(() => ms)
    for (let i = 0; i < 532; i++) trace.add('scroll', 'unknown', 1, 9, i)
    ms += 10001
    trace.add('resume', 'unknown', 2)
    const snapshot = trace.take()
    assert.equal(snapshot.dropped, 532)
    assert.equal(snapshot.opening.length, 24)
    assert.deepEqual(snapshot.rows, [[10001, 'resume', 'unknown', 2, 9, 0, 0, 0]])
    assert.equal(trace.take(), undefined)
    assert.equal(trace.active, false)
})

test('a menu tap freezes only the preceding window; further reading invalidates it', () => {
    for (const resume of [false, true]) {
        const trace = new TraceBuffer(() => 0)
        for (let i = 0; i < 520; i++) trace.add('scroll', 'released', 1)
        trace.mark()
        if (resume) trace.resume()
        trace.add('down', 'held', 1)
        const clip = trace.take()
        assert.equal(clip.rows.length, 512)
        assert.equal(clip.dropped, resume ? 9 : 8)
        assert.equal(clip.rows.at(-1)[1], resume ? 'down' : 'scroll')
    }
})

test('minute cap stops collection, no automatic transfer; clear is irreversible', t => {
    t.mock.timers.enable({ apis: ['setTimeout'] })
    let expired = 0
    let time = 0
    const trace = new TraceBuffer(() => time, () => expired++)
    trace.add('open', 'unknown', 0)
    time += 60000
    t.mock.timers.tick(60000)
    assert.equal(expired, 1)
    assert.equal(trace.active, false)
    trace.add('down', 'held', 1)
    const snapshot = trace.take()
    assert.equal(snapshot.elapsed, 60000)
    assert.equal(snapshot.rows.length, 0)
    assert.equal(snapshot.opening.length, 1)
    const other = new TraceBuffer()
    other.clear()
    assert.equal(other.take(), undefined)
})

test('navigation classifies same-document fragments without serializing targets', () => {
    const trace = new ReaderTrace(true)
    for (const [n, href] of [[37,'first'], [37,'first'], [37,'different'], [40,'another']])
        trace.navigate(n, 'file:///secret-' + href, true)
    const report = trace.take()
    assert.deepEqual(report.rows.map(r => r[1]), ['resume','toc','repeat','fragment','another'])
    assert.ok(report.rows.every(r => r[4] === 9))
    assert.doesNotMatch(JSON.stringify(report), /secret|file:|different/)
})
