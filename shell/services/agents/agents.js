.pragma library
// Agent permissions (spec 6.2): reads are free, the agent's own screen is free, the owner's
// desktop needs one approval per agent session. A question nobody waits for any more is taken back. Pure state helpers; Agents.qml holds the state.

var READ_ACTIONS = ["windows", "workspaces", "focused", "notifications", "battery", "network", "screenshot", "hud_message"];

function empty() { return { pending: [], decisions: {}, granted: {} }; }
function copy(s) { return { pending: s.pending.slice(), decisions: Object.assign({}, s.decisions), granted: Object.assign({}, s.granted) }; }

function needsApproval(s, agent, action, ownScreen) {
    return !(READ_ACTIONS.indexOf(action) !== -1 || ownScreen || s.granted[agent]);
}
function request(s, req) {
    var n = copy(s);
    if (!n.pending.some(function (p) { return p.id === req.id; }) && !(req.id in n.decisions)) n.pending = front(n.pending.concat([req]));
    return n;
}
function decide(s, id, ok) {
    var n = copy(s), req = n.pending.filter(function (p) { return p.id === id; })[0];
    if (!req) return s;
    n.pending = n.pending.filter(function (p) { return p.id !== id; });
    n.decisions[id] = ok ? "approved" : "denied";
    if (ok) n.granted[req.agent] = true;
    return n;
}
// The agent stopped waiting. An answer that was already given stays, or it would be lost.
function withdraw(s, id) {
    var n = copy(s);
    n.pending = n.pending.filter(function (p) { return p.id !== id; });
    return n;
}
function later(s, id) {
    var n = copy(s);
    n.pending = front(s.pending.map(function (p) { return p.id === id ? Object.assign({}, p, { later: true }) : p; }));
    return n;
}
function front(list) { return list.filter(function (p) { return !p.later; }).concat(list.filter(function (p) { return p.later; })); }
// Questions of agents that died while waiting.
function expire(s, nowMs, maxMs) {
    var n = copy(s);
    n.pending = n.pending.filter(function (p) { return nowMs - (p.t || 0) < maxMs; });
    return n;
}
var WORDS = { type_text: "type", press_keys: "press", click: "click", clipboard_read: "read the clipboard", close_window: "close", move_window: "move",
              focus_window: "go to", switch_workspace: "switch to", open: "open", browser_open: "open a browser at" };
function words(req) { return (WORDS[req.action] || req.action) + (req.target ? " " + req.target : ""); }
function decision(s, id) {
    if (id in s.decisions) return s.decisions[id];
    return s.pending.some(function (p) { return p.id === id; }) ? "pending" : "unknown";
}
function pulse(list, item, max) { return [item].concat(list || []).slice(0, max || 50); }
