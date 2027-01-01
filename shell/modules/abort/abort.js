.pragma library
// Abort key (spec 6.1): the first press interrupts every running agent (like Ctrl-C; work and
// sessions are kept); a second press within 2 seconds kills them.

var WINDOW_MS = 2000;

function press(state, nowMs) {
    if (state && state.armedUntil && nowMs <= state.armedUntil) return { action: "kill", state: { armedUntil: 0 } };
    return { action: "interrupt", state: { armedUntil: nowMs + WINDOW_MS } };
}

// Orca panes worth stopping: anything not already finished or idle.
function targets(crew) {
    return (crew || []).filter(function (m) { return m.state === "working" || m.state === "needs"; }).map(function (m) { return m.handle; });
}
