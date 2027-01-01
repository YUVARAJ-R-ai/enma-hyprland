.pragma library
// Orca crew (spec 6.1): live agent panes from `orca terminal list --json` + hook last-status.json.

var NEEDS = ["Notification", "PermissionRequest", "Elicitation"];
var DONE = ["Stop", "StopFailure", "SessionEnd"];
var STATES = { working: "working", done: "finished", waiting: "needs", blocked: "needs", idle: "idle" };   // Orca's words -> ours

function stateOf(st) {
    if (!st) return "idle";
    if (st.agentPresence && st.agentPresence.ended) return "finished";
    var e = st.hookEventName, own = STATES[st.payload && st.payload.state];
    if (e === "SessionStart" && own !== "working") return "idle";      // just opened, nothing asked yet
    if (NEEDS.indexOf(e) !== -1) return "needs";
    // Orca knows better than the last event: a subagent can stop after its agent did. An event we don't know means it is busy.
    return own || (DONE.indexOf(e) !== -1 ? "finished" : e ? "working" : "idle");
}

// When the agent entered its state (ms), or 0 when Orca doesn't say.
function sinceOf(st) {
    var m = st && st.payload && st.payload.mainAgent;
    return Number((m && m.stateStartedAt) || (st && st.stateStartedAt)) || 0;
}

function base(p) { var s = String(p || "").replace(/\/+$/, ""); return s ? s.substring(s.lastIndexOf("/") + 1) : "floating"; }

function crew(terminals, status) {
    var entries = (status && status.entries) || {};
    return (terminals || []).filter(function (t) { return t && t.agentIdentity; }).map(function (t) {
        return { handle: t.handle, project: base(t.worktreePath), path: t.worktreePath || "", title: t.title || "",
                 agent: t.agentIdentity, state: stateOf(entries[t.tabId + ":" + t.leafId]), since: sinceOf(entries[t.tabId + ":" + t.leafId]) };
    }).sort(function (a, b) { return a.project < b.project ? -1 : a.project > b.project ? 1 : a.title < b.title ? -1 : a.title > b.title ? 1 : 0; });
}

function groups(list) {
    var order = [], by = {};
    (list || []).forEach(function (m) { if (!by[m.project]) { by[m.project] = []; order.push(m.project); } by[m.project].push(m); });
    return order.map(function (p) { return { project: p, members: by[p] }; });
}

function counts(list) {
    var c = { working: 0, needs: 0, finished: 0, idle: 0 };
    (list || []).forEach(function (m) { c[m.state] = (c[m.state] || 0) + 1; });
    return c;
}
