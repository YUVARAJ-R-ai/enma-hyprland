import QtQuick
import QtTest
import "../services/orca/crew.js" as C

TestCase {
    name: "crew"
    readonly property var terms: [
        { handle: "h1", tabId: "t1", leafId: "l1", worktreePath: "/p/scora", title: "fix tests", agentIdentity: "claude" },
        { handle: "h2", tabId: "t2", leafId: "l2", worktreePath: "/p/scora", title: "docs", agentIdentity: "codex" },
        { handle: "h3", tabId: "t3", leafId: "l3", worktreePath: "", title: "~", agentIdentity: null },
        { handle: "h4", tabId: "t4", leafId: "l4", worktreePath: "/p/atlas", title: "plan", agentIdentity: "claude" }
    ]
    readonly property var status: ({ entries: {
        "t1:l1": { hookEventName: "PreToolUse" },
        "t2:l2": { hookEventName: "Notification" },
        "t4:l4": { hookEventName: "Stop" } } })
    function test_state_of() {
        compare(C.stateOf({ hookEventName: "UserPromptSubmit" }), "working")
        compare(C.stateOf({ hookEventName: "PermissionRequest" }), "needs")
        compare(C.stateOf({ hookEventName: "Stop" }), "finished")
        compare(C.stateOf({ hookEventName: "PreToolUse", agentPresence: { ended: true } }), "finished")
        compare(C.stateOf(undefined), "idle")
        compare(C.stateOf({ hookEventName: "PostToolUseFailure" }), "working")                              // a failed command is not the end
        compare(C.stateOf({ hookEventName: "PostToolUseFailure", payload: { state: "working" } }), "working")
        compare(C.stateOf({ hookEventName: "SubagentStop", payload: { state: "done" } }), "finished")
        compare(C.stateOf({ hookEventName: "SubagentStop", payload: { state: "working" } }), "working")
        compare(C.stateOf({ hookEventName: "PermissionRequest", payload: { state: "working" } }), "needs")
        compare(C.stateOf({ hookEventName: "SessionStart", payload: { state: "done" } }), "idle")           // open and unused: never "finished"
    }
    function test_crew_only_agents_grouped() {
        const c = C.crew(terms, status)
        compare(c.map(m => m.handle + ":" + m.state), ["h4:finished", "h2:needs", "h1:working"])
        compare(C.groups(c).map(g => g.project + g.members.length), ["atlas1", "scora2"])
        compare(C.counts(c), { working: 1, needs: 1, finished: 1, idle: 0 })
    }
    function test_crew_bad_input() { compare(C.crew(null, null), []) }
}
