import QtQuick
import QtTest
import "../services/keys/keys.js" as K

TestCase {
    name: "keys"
    function test_endings() {
        const code = e => K.read(Object.assign({ out: "", exit: 0, crashed: false, late: false }, e)).code
        compare(code({ late: true, exit: 9, crashed: true }), "slow")
        compare(code({ crashed: true }), "crash")
        compare(code({ exit: 127 }), "missing"); compare(code({ exit: 126 }), "missing")
        compare(code({ exit: 1 }), "old")
        compare(code({}), "bad"); compare(code({ out: "[]" }), "bad"); compare(code({ out: "null" }), "bad")
        compare(code({ out: '{"version":2,"ok":true}' }), "version")
        compare(code({ out: '{"version":1}' }), "unexpected")
        compare(K.read({ out: '{"version":1,"ok":false,"error":{"code":"locked","message":"m"}}', exit: 4 }).text, "m")
        verify(K.read({ out: '{"version":1,"ok":true,"new":1}', exit: 0 }).ok)
    }
    function test_groups_ignore_nonsense() {
        const g = K.groups({ keys: [null, 3, { name: "--global", scope: "global" }, { name: "A", scope: "global", projectId: null }, { name: "B", scope: "project", projectId: "p9", project: "lost" }, { name: "C", scope: "project" }], projects: [{ id: "p1", name: "one", folders: ["/x"] }, {}] })
        compare(g.map(x => x.name + ":" + x.keys.map(k => k.name)), ["Everywhere:A", "one:", "lost:B"])
        compare(K.groups(null).length, 1)
    }
    function test_agents() {
        compare(K.who([]), "only for you"); compare(K.who(["all"]), "for every agent"); compare(K.who(undefined), "only for you")
        compare(K.who({ 0: "claude", length: 1 }), "for claude")   // what a Repeater hands over
        compare(K.switched([], "claude"), "claude"); compare(K.switched(["claude", "own"], "claude"), "own"); compare(K.switched(["claude"], "claude"), "none")
        compare(K.switched(["all"], "claude"), "claude"); compare(K.switched(["claude"], "all"), "all")
        verify(K.known(["own"]).indexOf("own") > 0); verify(K.known(["all"]).indexOf("all") < 0)
    }
    function test_states() {
        verify(K.state({ state: "unlocked" }).write); verify(!K.state({ state: "locked" }).write)
        verify(K.state({ state: "not_set_up" }).setup); verify(K.state({ state: "later" }).text !== ""); compare(K.state(null).text, "")
    }
    function test_warnings() {
        compare(K.warnings({ state: "not_set_up", backup: { madeAt: null } }), [])
        compare(K.warnings({ state: "unlocked", backup: { madeAt: "x", outOfDate: false } }), [])
        const w = K.warnings({ state: "unlocked", backup: { madeAt: null }, plainKeys: [{ file: "/a/.env", count: 2 }], oldKeys: [{ name: "A", ageDays: 120 }], vaults: [{ project: "p", outOfDate: [".env"] }] }).map(x => x.text)
        compare(w.length, 4); compare(w[1], "2 plain keys in /a/.env"); compare(K.warnings({ state: "locked", backup: { madeAt: "x" }, plainKeys: [{ file: "/a b/.env", count: 1 }] })[0].command, "cd '/a b' && zepher key import .env"); verify(w[2].indexOf("A (120 days)") > 0); verify(w[3].indexOf("(.env)") > 0)
        compare(K.problems({ problems: [{ message: "m" }] }, { problems: [{ message: "m" }, {}] }), ["m"])
    }
    // A key of several lines must arrive as it was copied.
    TextInput { id: field; echoMode: TextInput.Password }
    TextEdit { id: source }
    function test_lines_survive_pasting() {
        source.text = "a\nb"; source.selectAll(); source.copy()
        field.text = ""; field.paste()
        compare(field.text, "a\nb")
    }
}
