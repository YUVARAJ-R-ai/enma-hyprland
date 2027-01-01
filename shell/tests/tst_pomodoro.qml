import QtQuick
import QtTest
import "../services/pomodoro/pomodoro.js" as P

TestCase {
    name: "Pomodoro"
    readonly property var c: ({ focus: 25, short: 5, long: 15, rounds: 4 })
    readonly property int min: 60000

    function test_a_whole_cycle() {
        let s = P.fresh(c, "d1"), seen = []
        for (let i = 0; i < 9; i++) { seen.push(s.phase + s.round); s = P.next(s, c, true, "d1") }
        compare(seen, ["focus1", "short1", "focus2", "short2", "focus3", "short3", "focus4", "long4", "focus1"])
        compare(s.done, 5)
    }
    function test_pause_keeps_the_time() {
        let s = P.toggle(P.fresh(c, "d1"), c, 1000)
        compare(P.left(s, 1000 + 10 * min), 15 * min)
        s = P.toggle(s, c, 1000 + 10 * min)
        compare(P.left(s, 1000 + 99 * min), 15 * min)
        s = P.toggle(s, c, 1000 + 99 * min)
        compare(P.left(s, 1000 + 100 * min), 14 * min)
    }
    function test_skipping_does_not_count() { compare(P.next(P.fresh(c, "d1"), c, false, "d1").done, 0) }
    function test_a_new_day_counts_from_nothing() { compare(P.next(P.fresh(c, "d1", 6), c, true, "d2").done, 1) }
    function test_a_changed_length_counts_from_the_next_start() { compare(P.left(P.toggle(P.fresh(c, "d1"), { focus: 50 }, 0), 0), 50 * min) }
    function test_add() {
        const s = P.toggle(P.fresh(c, "d1"), c, 0)
        compare(P.left(P.add(s, 5 * min, 0), 0), 30 * min)
        compare(P.left(P.add(s, -60 * min, 0), 0), min)
        compare(P.left(P.add(s, 900 * min, 0), 0), 180 * min)
    }
    function test_load() {
        const s = P.toggle(P.fresh(c, "d1"), c, 0)
        compare(P.load(s, c, 5 * min, "d2"), s)                        // counting over midnight
        compare(P.load(s, c, 99 * min, "d2").on, false)                // ended while the laptop was off, yesterday
        compare(P.load(s, c, 99 * min, "d1"), s)                       // today: it ends now, and counts
        ;[null, {}, 7, { phase: "nap" }, Object.assign({}, s, { until: "soon" }), Object.assign({}, s, { round: 0 })].forEach(b => compare(P.load(b, c, 0, "d1").on, false))
    }
    function test_words() {
        let s = P.fresh(c, "d1")
        compare(P.line(s, 0).text, "")
        s = P.toggle(s, c, 0)
        compare(P.line(s, 0).text, "Focus 25m")
        compare(P.line(s, 24 * min + 1).text, "Focus 1m")
        compare(P.line(P.toggle(s, c, 10 * min), 0).text, "Paused 15m")
        compare(P.line(P.toggle(P.add(s, 5 * min, 0), c, 0), 0).text, "Paused 30m")   // longer than a whole round, still paused
        compare(P.line(P.next(s, c, true, "d1"), 0), { text: "Break next", waiting: true })
        compare(P.clock(25 * min), "25:00"); compare(P.clock(61500), "1:02"); compare(P.clock(0), "0:00")
    }
}
