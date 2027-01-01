import QtQuick
import QtTest
import "../modules/cockpit/cockpit.js" as C
import "../services/orca/crew.js" as Crew

TestCase {
    name: "cockpit"
    readonly property var bat: ({ present: true, level: 0.64, charging: false, full: false, toEmpty: 11400, toFull: 0 })

    function test_hour() { compare([23, 0, 1, 11, 12, 22].map(h => C.hour(h).animal), ["Rat", "Rat", "Ox", "Horse", "Horse", "Boar"]); compare(C.hour(12).kanji, "午") }
    function test_duration() { compare(C.duration(11400), "3 h 10 min"); compare(C.duration(11400, true), "3 hours 10 minutes"); compare(C.duration(3600, true), "1 hour"); compare(C.duration(5), "1 min") }
    function test_battery() {
        compare(C.battery(bat).short, "3 h 10 min of battery")
        compare(C.battery(Object.assign({}, bat, { charging: true, toEmpty: 0, toFull: 2400 })).short, "Full in 40 min")
        compare(C.battery(Object.assign({}, bat, { toEmpty: 0 })).short, "64% battery")
        compare(C.battery({ present: false, level: 0 }).f, 1)
    }
    function test_gauges() {
        compare(C.memory({ total: 16777216, used: 10276045 }).short, "Memory 9.8 of 16 GB")
        compare(C.disk({ mount: "/mnt/drive1", avail: 27917287424, pct: 0.85 }).short, "Disk 26 GB free on drive1")
        compare(C.disk(null).f, 0)
    }
    function test_cards() {
        const g = Crew.groups(Crew.crew([
            { handle: "a", tabId: "1", leafId: "1", worktreePath: "/p/atlas", agentIdentity: "claude" },
            { handle: "b", tabId: "2", leafId: "2", worktreePath: "/p/hunter", agentIdentity: "claude" },
            { handle: "c", tabId: "3", leafId: "3", worktreePath: "/p/hunter", agentIdentity: "codex" }],
            { entries: { "1:1": { hookEventName: "PreToolUse", payload: { mainAgent: { stateStartedAt: 160000 } } }, "3:3": { hookEventName: "Notification" } } }))
        const c = C.cards(g, 1000000)
        compare(c.map(x => x.name + "|" + x.text + "|" + x.handle), ["hunter|Needs an answer from you|c", "atlas|Working for 14 minutes|a"])
        compare(C.cards([], 0), [])
    }
    function test_say() {
        const base = { cards: [], asks: "", battery: bat, disk: null, diskLevel: "ok", quests: 0, voice: "ink" }
        const w = (n, k) => ({ name: n, waiting: k })
        const s = o => C.say(Object.assign({}, base, o))
        compare(s({}), "Nothing needs you right now.")
        compare(s({ quests: 1 }), "No agent needs you. 1 quest is still open.")
        compare(s({ battery: Object.assign({}, bat, { level: 0.1 }), quests: 3 }), "The battery is at 10%. Plug in soon.")
        compare(s({ cards: [w("Hunter", 1), w("x", 0)], voice: "parchment" }), "Hunter has asked a question. The other can wait.")
        compare(s({ cards: [w("Hunter", 1), w("x", 2)] }), "3 agents need an answer. Start with Hunter.")
        compare(s({ asks: "codex", cards: [w("Hunter", 1)] }), "codex asks to use your desktop.")
        ;["suit", "wash", "parchment", "plates", "web", "poster", "ink"].forEach(v => verify(s({ cards: [w("Hunter", 1)], voice: v }).indexOf("Hunter") !== -1, v))
    }
    function test_apps() { compare(C.apps([{ id: "thunar" }, { id: "dev.noctalia.luciole" }, { id: "orca" }]).map(a => a.label + ":" + a.entry.id), ["Orca:orca", "Files:dev.noctalia.luciole"]) }
    function test_long_press() {
        verify(C.longPress('[{"longPress":true,"arg":"os-rise:summon"}]')); verify(!C.longPress('[{"longPress":false,"arg":"os-rise:summon"}]')); verify(!C.longPress(""))
    }
}
