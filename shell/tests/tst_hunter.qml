import QtQuick
import QtTest
import "../services/hunter/hunter.js" as H

TestCase {
    name: "hunter"
    readonly property double noon: new Date(2026, 11, 24, 12, 0).getTime()
    function answer(at, more) {
        const on = H.dayKey(at)
        return Object.assign({ connected: true, canQuest: true, canMoney: false, note: "", queue: [], parts: {
            hunter: { at: at, on: on, v: { level: 7, xp: 1310, xp_needed: 1400, gold: 240, streak: 12, rank: "E", streak_state: "ends_today" } },
            quests: { at: at, on: on, v: { done: 1, waiting: 1, today_total: 3, today: [
                { id: "a", title: "Late", due_date: "2026-12-22", due_time: null, important: false, difficulty: "D", xp: 100, reported_at: null },
                { id: "b", title: "Run", due_date: "2026-12-24", due_time: "07:30:00", important: true, difficulty: "E", xp: 50, reported_at: null },
                { id: "c", title: "Told", due_date: "2026-12-24", due_time: null, important: false, difficulty: "E", xp: 50, reported_at: "2026-12-24T04:40:12.310Z" }] } } } }, more || {})
    }
    function test_nothing_known() {
        const v = H.view(null, noon, false)
        verify(v.offline && v.stale && !v.connected); compare(v.left, 0); compare(v.quests, []); compare(v.silent, "")
    }
    function test_fresh() {
        const v = H.view(answer(noon - 60000), noon, false)
        compare([v.level, v.rank, v.xp, v.xpNeeded, v.streak, v.streakEnds, v.left, v.asOf], [7, "E", 1310, 1400, 12, true, 2, ""])
        compare(v.quests.map(q => q.title), ["Late", "Run"])
        compare(v.list.map(q => q.state), ["open", "open", "waiting"])
        compare(v.list.map(q => q.late), [true, false, false]); compare(v.list[1].time, "07:30")
    }
    function test_reported_here_but_not_sent() {
        const e = { n: "1", kind: "done", quest: "b", text: "Run", state: "waiting", why: "" }
        let v = H.view(answer(noon, { queue: [e] }), noon, false)
        compare(v.list[1].state, "unsent"); compare(v.left, 1); compare(v.queue, [])     // the quest itself says so
        v = H.view(answer(noon, { queue: [Object.assign({}, e, { state: "aside" })] }), noon, false)
        compare(v.list[1].state, "open"); compare(v.queue.length, 1)
    }
    function test_more_than_fifty() {
        const a = answer(noon); a.parts.quests.v.today_total = 63
        compare(H.view(a, noon, false).left, 62)
    }
    function test_age() {
        compare(H.view(answer(noon - 2 * 3600000), noon, true).asOf, "as of 10:00")
        compare(H.view(answer(noon + 2 * 3600000), noon + 3 * 3600000, false).asOf, "as of 2:00 PM")
        const y = H.view(answer(noon - 86400000 + 1), noon, false)      // yesterday, less than a day ago
        verify(y.stale && !y.offline); compare([y.level, y.streak, y.left, y.quests.length, y.asOf], [7, 0, 0, 0, "as of 23 December"])
        const old = H.view(answer(noon - 8 * 86400000), noon, false)
        verify(old.offline && old.stale); compare(old.silent, "Hunter has not answered since 16 December.")
    }
    function test_broken_streak_is_not_shown_as_running() {
        const a = answer(noon); a.parts.hunter.v.streak_state = "broken"
        compare(H.view(a, noon, false).streak, 0)
    }
    function test_money() {
        compare([18000, 120050, 12000000, -4550, 0, 1234567800].map(H.rupees), ["₹180", "₹1,200.50", "₹1,20,000", "-₹45.50", "₹0", "₹1,23,45,678"])
        const a = answer(noon); a.parts.finance = { at: noon - 3600000, on: "2026-12-24", v: { spent_today: 1 } }
        const v = H.view(a, noon, true); compare(v.money.spent_today, 1); compare(v.moneyAsOf, "as of 11:00")
        a.parts.finance.on = "2026-12-23"; compare(H.view(a, noon, true).money, null)
    }
    function test_steps() {
        compare([0, 1, 2, 3, 4, 9].map(t => H.wait(-1, t)), [5, 15, 30, 60, 0, 0])
        compare([H.wait(0, 0), H.wait(12, 9)], [0, 12])
    }
    function test_news() {
        compare(H.words({ kind: "waiting", titles: ["Run"] }), "“Run” is waiting for your OK in Hunter")
        compare(H.words({ kind: "waiting", titles: ["a", "b"] }), "2 quests are waiting for your OK in Hunter")
        verify(H.words({ kind: "streak", days: 12 }).indexOf("12 days") > 0)
        ;["broken", "money"].forEach(k => verify(H.words({ kind: k, count: 1 }), k))
        compare(H.words({ kind: "text", text: "x" }), "x")
    }
}
