import QtQuick
import QtTest
import "../services/phone/phone.js" as P
import "../services/agents/agents.js" as A

TestCase {
    name: "phone_agents"
    function test_devices() {
        compare(P.devices("abc123 Pixel 7\n\nzz9 Tab\n"), [{ id: "abc123", name: "Pixel 7" }, { id: "zz9", name: "Tab" }])
        compare(P.devices(""), [])
    }
    function test_away() { verify(!P.away(1000, 20000, 30000)); verify(P.away(1000, 40000, 30000)); verify(!P.away(0, 99999, 30000)) }
    function test_approvals() {
        let s = A.empty()
        verify(!A.needsApproval(s, "claude-1", "screenshot", false))     // read
        verify(!A.needsApproval(s, "claude-1", "type", true))            // own screen
        verify(A.needsApproval(s, "claude-1", "type", false))
        s = A.request(s, { id: "r1", agent: "claude-1", action: "type", target: "kitty" })
        s = A.request(s, { id: "r1", agent: "claude-1", action: "type", target: "kitty" })
        compare(s.pending.length, 1)
        s = A.decide(s, "r1", true)
        compare(s.pending.length, 0); compare(A.decision(s, "r1"), "approved")
        verify(!A.needsApproval(s, "claude-1", "click", false))         // one approval per session
        verify(A.needsApproval(s, "codex-2", "click", false))
        s = A.request(s, { id: "r2", agent: "codex-2", action: "clipboard_read" })
        s = A.decide(s, "r2", false)
        compare(A.decision(s, "r2"), "denied"); compare(A.decision(s, "zz"), "unknown")
        compare(A.decision(A.request(A.empty(), { id: "r3", agent: "a", action: "type" }), "r3"), "pending")
    }
    function test_a_question_the_agent_took_back_is_gone() {
        let s = A.request(A.empty(), { id: "old", agent: "claude-1", action: "type_text" })
        s = A.request(s, { id: "new", agent: "codex-2", action: "click" })
        s = A.withdraw(s, "old")
        compare(s.pending.map(p => p.id), ["new"]); compare(A.decision(s, "old"), "unknown")
        s = A.decide(s, "old", true)                                     // a press that comes too late
        verify(A.needsApproval(s, "claude-1", "click", false))
        compare(A.decision(s, "old"), "unknown")
        s = A.decide(s, "new", true)
        compare(A.later(A.request(A.request(A.empty(), { id: "1" }), { id: "2" }), "1").pending.map(p => p.id), ["2", "1"])
        compare(A.request(A.later(A.request(A.empty(), { id: "1" }), "1"), { id: "2" }).pending.map(p => p.id), ["2", "1"])   // a new one is shown before a put off one
        compare(A.decision(A.withdraw(s, "new"), "new"), "approved")     // answered in the last moment: the answer stays
    }
    function test_a_question_of_a_dead_agent_expires() {
        let s = A.request(A.empty(), { id: "a", agent: "x", action: "click", t: 1000 })
        s = A.request(s, { id: "b", agent: "y", action: "click", t: 50000 })
        compare(A.expire(s, 75999, 75000).pending.length, 2)
        compare(A.expire(s, 76000, 75000).pending.map(p => p.id), ["b"])
    }
    function test_the_question_in_words() {
        compare(A.words({ action: "type_text", target: "“hi” into kitty" }), "type “hi” into kitty")
        compare(A.words({ action: "close_window", target: "nvim (kitty)" }), "close nvim (kitty)")
        compare(A.words({ action: "clipboard_read", target: "" }), "read the clipboard")
        compare(A.words({ action: "something_new", target: "x" }), "something_new x")
    }
    function test_activity_ring() {
        let l = []
        for (let i = 0; i < 60; i++) l = A.pulse(l, { i: i }, 50)
        compare(l.length, 50); compare(l[0].i, 59)
    }
}
