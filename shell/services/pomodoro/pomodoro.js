.pragma library
// Pomodoro rules, without a clock of their own. State: { on, phase: focus|short|long, run, wait, until, left, round, done, day }.
// wait: the phase has not been started yet.
// until counts while it runs, left while it stands; all in ms. c: { focus, short, long, rounds }, in minutes.

var MIN = 60000;
var NAME = { focus: "Focus", short: "Short break", long: "Long break" };

function length(phase, c) { return c[phase] * MIN; }
function fresh(c, day, done) { return { on: false, phase: "focus", run: false, until: 0, left: length("focus", c), round: 1, done: done || 0, day: day }; }
function left(s, now) { return Math.max(0, s.run ? s.until - now : s.left); }

// A saved state is only trusted when it is whole. Yesterday's is over, unless it is still counting.
function load(saved, c, now, day) {
    var s = saved, num = function (v) { return typeof v === "number" && isFinite(v) && v >= 0; };
    if (!s || !NAME[s.phase] || !num(s.until) || !num(s.left) || !num(s.round) || s.round < 1 || !num(s.done)) return fresh(c, day);
    if (s.day === day || (s.run && s.until > now)) return s;
    return fresh(c, day);
}

function toggle(s, c, now) {
    if (s.run) return Object.assign({}, s, { run: false, left: left(s, now) });
    return Object.assign({}, s, { on: true, run: true, wait: false, until: now + (s.on ? s.left : length(s.phase, c)) });
}

// The phase after this one, standing still. finished: it ran to its end, so a focus round counts for today.
function next(s, c, finished, day) {
    var focus = s.phase === "focus", last = s.round >= c.rounds;
    var phase = focus ? (last ? "long" : "short") : "focus";
    return { on: true, phase: phase, run: false, wait: true, until: 0, left: length(phase, c),
             round: focus ? s.round : s.phase === "long" ? 1 : s.round + 1,
             done: (s.day === day ? s.done : 0) + (focus && finished ? 1 : 0), day: day };
}

// More or less time; never under a minute, so "less" cannot end a round by accident.
function add(s, ms, now) {
    var l = Math.min(180 * MIN, Math.max(MIN, left(s, now) + ms));
    return Object.assign({}, s, s.run ? { until: now + l } : { left: l });
}

function clock(ms) { var t = Math.ceil(ms / 1000), s = t % 60; return Math.floor(t / 60) + ":" + (s < 10 ? "0" : "") + s; }

// For the small shape. While it only waits to be started, anything else worth saying goes first.
function line(s, now) {
    if (!s.on) return { text: "", waiting: false };
    var short = s.phase === "focus" ? "Focus" : "Break", l = left(s, now), m = Math.ceil(l / MIN) + "m";
    if (s.run) return { text: short + " " + m, waiting: false };
    return s.wait ? { text: short + " next", waiting: true } : { text: "Paused " + m, waiting: false };
}
