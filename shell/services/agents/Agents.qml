pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "../flightlog"
import "agents.js" as A

// What agents do through the cockpit tools (spec 6.2): every action lights the HUD blue and goes
// to the Flight Log. Desktop actions need one approval per agent session (a HUD prompt + one key).
Singleton {
    id: root

    property var approvals: A.empty()
    property var activity: []
    property bool acting: false
    readonly property var pending: approvals.pending
    readonly property bool ownScreen: ((Settings.module("agents") || { options: {} }).options.actOn || "own") === "own"
    signal approvalNeeded(var req)

    function act(agent, action, detail) {
        activity = A.pulse(activity, { t: Date.now(), agent: agent, action: action, detail: detail }, 50)
        FlightLog.log("agent", agent + ": " + action + (detail ? " " + detail : ""), { agent: agent })
        acting = true
        settle.restart()
    }
    function requestApproval(id, agent, action, target, onOwnScreen) {
        if (!A.needsApproval(approvals, agent, action, onOwnScreen)) return "approved"
        approvals = A.request(approvals, { id: id, agent: agent, action: action, target: target, t: Date.now() })
        approvalNeeded(pending[pending.length - 1])
        return "pending"
    }
    function decisionOf(id) { return A.decision(approvals, id) }
    function withdraw(id) { approvals = A.withdraw(approvals, id); return A.decision(approvals, id) }
    function words(req) { return A.words(req) }
    // The question on screen is always the first one: "later" sends it to the back.
    function approve(id) { if (id || pending.length) approvals = A.decide(approvals, id || pending[0].id, true) }
    function deny(id) { if (id || pending.length) approvals = A.decide(approvals, id || pending[0].id, false) }
    function later(id) { approvals = A.later(approvals, id) }

    // The tools take a question back after a minute. This is for an agent that was killed while it waited.
    property int maxAge: 75000
    onPendingChanged: {
        tidy.stop()
        if (!pending.length) return
        tidy.interval = Math.max(100, Math.min(...pending.map(p => p.t)) + maxAge - Date.now())
        tidy.start()
    }
    Timer { id: tidy; onTriggered: root.approvals = A.expire(root.approvals, Date.now(), root.maxAge) }
    Timer { id: settle; interval: Theme.motion.pulse * 4; onTriggered: root.acting = false }

    IpcHandler {
        target: "agents"
        function activity(agent: string, action: string, detail: string): string { root.act(agent, action, detail); return "ok" }
        function request(id: string, agent: string, action: string, target: string, ownScreen: bool): string {
            return root.requestApproval(id, agent, action, target, ownScreen)
        }
        function decision(id: string): string { return root.decisionOf(id) }
        function withdraw(id: string): string { return root.withdraw(id) }
        function actOn(): string { return root.ownScreen ? "own" : "desktop" }
    }
}
