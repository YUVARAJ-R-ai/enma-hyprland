.pragma library
// The music session's thinking: cava lines, beats, and where each world draws its progress.
// Screen places are in "stage units": origin in the middle, y down, 1 = the screen's height.

var BARS = 32;

// "12;40;...;" with 0..1000 per bar -> 32 numbers 0..1, or null for a broken line.
function parse(line) {
    var p = String(line).split(";"), out = [];
    for (var i = 0; i < BARS; i++) {
        var v = p[i] === undefined || p[i] === "" ? NaN : Number(p[i]);
        if (!(v >= 0)) return null;
        out.push(Math.min(1, v / 1000));
    }
    return out;
}

function mean(a, from, to) {
    var s = 0;
    for (var i = from; i < to; i++) s += a[i];
    return s / (to - from);
}

function start() { return { avg: 0, slow: 0, since: 9, sinceDrop: 9, bass: 0, treble: 0, all: 0, beat: false, drop: false }; }

// One frame. Beat: the bass jumps above its running average. Drop: everything gets loud after a quiet stretch.
function step(s, bars, dt) {
    var bass = mean(bars, 0, 5), all = mean(bars, 0, BARS), since = s.since + dt, sinceDrop = s.sinceDrop + dt;
    var beat = bass > 0.12 && bass > s.avg * 1.3 + 0.04 && since > 0.24 && bass > s.bass;
    var drop = all > 0.3 && all > s.slow * 2.2 && sinceDrop > 8;
    return {
        avg: s.avg + (bass - s.avg) * (1 - Math.exp(-dt / 0.35)), slow: s.slow + (all - s.slow) * (1 - Math.exp(-dt / 3)),
        since: beat ? 0 : since, sinceDrop: drop ? 0 : sinceDrop,
        bass: bass, treble: mean(bars, 20, BARS), all: all, beat: beat, drop: drop
    };
}

// Seconds since each of the last eight beats, newest first; 99 = none.
function ages(times, now) {
    var a = [];
    for (var i = 0; i < 8; i++) a.push(i < times.length ? now - times[i] : 99);
    return a;
}

// Per scene: progress shape, the centre as a place in the picture, its size, and how the picture is cut.
// tone: 0 = the background becomes the world's line drawing, 1 = it stays the picture. cut: nearness that is "in front".
var SCENES = {
    reactor: { kind: "ring", from: 0.5, u: 0.30, v: 0.38, r: 0.36, tone: 0, cut: [0.5, 0.9] },
    circle: { kind: "ring", from: 0.7, u: 0.5, v: 0.44, r: 0.385, tone: 0, cut: [0.35, 0.8] },
    snow: { kind: "candle", u: 0.9, v: 0.36, r: 0.30, tone: 0.12, dim: 0.4, cut: [0.5, 0.9] },
    threads: { kind: "ring", from: 0, u: 0.36, v: 0.40, r: 0.34, tone: 0, cut: [0.5, 0.95] },
    strings: { kind: "line", u: 0.5, v: 0.5, r: 0.08, tone: 0, cut: [0.5, 0.9] },
    sea: { kind: "line", u: 0.5, v: 0.40, r: 0.29, tone: 0, cut: [0.5, 0.9] },
    strokes: { kind: "line", u: 0.5, v: 0.5, r: 0.08, tone: 1, cut: [0.16, 0.24] }
};
// Pictures whose composition asks for another place.
var PLACES = {
    "tony.jpg": { u: 0.187, v: 0.35 },
    "comic.jpg": { u: 0.43, v: 0.40, r: 0.40 },
    "shadow.jpg": { u: 0.38, v: 0.47, r: 0.37 },
    "battle.jpg": { tone: 0.3, dim: -0.25 },
    "wanted.jpg": { tone: 0.55 }
};

function stage(name, picture, aspect) {
    var scene = SCENES[name] ? name : "strokes";
    var p = Object.assign({}, SCENES[scene], PLACES[String(picture).split("/").pop()] || {});
    var wide = aspect > 1.6;   // the picture is 16:10 and covers the screen
    return { scene: scene, kind: p.kind, from: p.from || 0, r: p.r, tone: p.tone, dim: p.dim || 0, cut: p.cut,
             x: (p.u - 0.5) * (wide ? aspect : 1.6), y: p.kind === "line" && scene !== "sea" ? 0.44 : (p.v - 0.5) * (wide ? aspect / 1.6 : 1) };
}

function clamp(v) { return Math.max(0, Math.min(1, v)); }

// Which part of the song a place on the progress shape means.
function seekAt(s, x, y, aspect) {
    if (s.kind === "ring") { var f = Math.atan2(x - s.x, s.y - y) / (2 * Math.PI) - s.from; return f - Math.floor(f); }
    if (s.kind === "candle") return clamp((y - s.y) / s.r);
    return clamp((x / aspect + 0.5 - 0.05) / 0.9);
}
function near(s, x, y, aspect) {
    if (s.kind === "ring") return Math.abs(Math.hypot(x - s.x, y - s.y) - s.r) < 0.045;
    if (s.kind === "candle") return Math.abs(x - s.x) < 0.06 && y > s.y - 0.1 && y < s.y + s.r + 0.02;
    return y > s.y - s.r && y < s.y + 0.03;
}

function clock(sec) {
    var t = Math.max(0, Math.floor(sec || 0)), h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = t % 60;
    return (h ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (s < 10 ? "0" : "") + s;
}
