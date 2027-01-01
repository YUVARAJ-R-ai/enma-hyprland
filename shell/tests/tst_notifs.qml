import QtQuick
import QtTest
import "../services/notifs/notifs.js" as N

TestCase {
    name: "notifs"
    readonly property var rules: N.DEFAULT_RULES

    function test_window_rule() {
        compare(N.windowRule("Google Chrome", ""), "class:(?i)^(Google Chrome|Google-Chrome)$")
        compare(N.windowRule("Spotify", "spotify.x"), "class:(?i)^(spotify.x|Spotify)$")
        compare(N.windowRule("a|b,c", ""), "class:(?i)^(a.b.c)$"); compare(N.windowRule("", ""), "")
    }
    function test_agents_in_the_corner_are_not_held() {
        compare(N.route({ kind: "agent", urgent: false }, null, { focused: true, dnd: false }), { style: "raven", hold: false })
    }
    function test_classify_agent_person_app() {
        compare(N.classify({ appName: "Orca", summary: "done", body: "", urgency: 1 }, rules).kind, "agent")
        compare(N.classify({ appName: "KDE Connect", summary: "Mom", body: "hi", urgency: 1 }, rules).kind, "person")
        compare(N.classify({ appName: "Spotify", summary: "song", body: "", urgency: 0 }, rules).kind, "app")
        compare(N.classify({ appName: "x", summary: "q", body: "", urgency: 1, hints: { "x-os-rise-kind": "quest" } }, rules).kind, "quest")
    }
    function test_urgent() {
        verify(N.classify({ appName: "Spotify", summary: "s", body: "", urgency: 2 }, rules).urgent)
        verify(N.classify({ appName: "claude", summary: "Needs your input", body: "", urgency: 1 }, rules).urgent)
        verify(!N.classify({ appName: "claude", summary: "Finished", body: "", urgency: 1 }, rules).urgent)
        verify(N.classify({ appName: "kdeconnect", summary: "Mom: call me", body: "", urgency: 1 }, Object.assign({}, rules, { urgentPeople: ["mom"] })).urgent)
    }
    function test_route_defaults() {
        const st = N.DEFAULT_STYLES
        compare(N.route({ kind: "app", urgent: false }, st, { focused: true, dnd: false }), { style: "raven", hold: true })
        compare(N.route({ kind: "app", urgent: false }, st, { focused: false, dnd: false }), { style: "raven", hold: false })
        compare(N.route({ kind: "person", urgent: true }, st, { focused: true, dnd: false }), { style: "raven", hold: false })
        compare(N.route({ kind: "agent", urgent: false }, st, { focused: true, dnd: false }), { style: "raven", hold: false })
        compare(N.route({ kind: "agent", urgent: false }, st, { focused: false, dnd: true }), { style: "raven", hold: true })
        compare(N.route({ kind: "app", urgent: false }, { app: "whisper", person: "raven", agent: "system" }, { focused: true, dnd: false }), { style: "whisper", hold: false })
    }
    function test_scroll_groups_by_sender() {
        const s = N.scroll([{ appName: "Telegram", summary: "a" }, { appName: "Mail", summary: "b" }, { appName: "Telegram", summary: "c" }])
        compare(s.count, 3)
        compare(s.lines.map(l => l.who + ":" + l.count + ":" + l.latest), ["Telegram:2:c", "Mail:1:b"])
    }
    function test_ledger_and_summary() {
        const h = [
            { kind: "person", appName: "Telegram", summary: "hi", t: 1 },
            { kind: "agent", appName: "claude", summary: "done", t: 2 },
            { kind: "app", appName: "Steam", summary: "sale", t: 3 },
            { kind: "app", appName: "Steam", summary: "sale2", t: 4 },
            { kind: "quest", appName: "Hunter", summary: "quest", t: 5 }
        ]
        const l = N.ledger(h)
        compare(l.people.map(g => g.name + g.count), ["Telegram1"])
        compare(l.crew.map(g => g.name + g.count), ["Hunter1", "claude1"])
        compare(l.realm.map(g => g.name + g.count), ["Steam2"])
        compare(l.muted, 2)
        compare(N.summaryLine(l), "1 from people · 2 from the crew · 2 from the realm (muted)")
        compare(N.summaryLine(N.ledger([])), "Nothing waiting.")
    }
}
