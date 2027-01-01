.pragma library
// Telemetry parsers for /proc and /sys text (spec 5.9): real numbers only.

function cpu(prev, statText) {
    var m = /^cpu\s+(.+)$/m.exec(String(statText || ""));
    if (!m) return { usage: prev ? null : null, snap: prev };
    var v = m[1].trim().split(/\s+/).map(Number);
    var idle = v[3] + (v[4] || 0), total = v.reduce(function (a, b) { return a + b; }, 0);
    var usage = prev && total > prev.total ? 1 - (idle - prev.idle) / (total - prev.total) : null;
    return { usage: usage, snap: { idle: idle, total: total } };
}

function mem(text) {
    var f = {};
    String(text || "").split("\n").forEach(function (l) { var m = /^(\w+):\s+(\d+)/.exec(l); if (m) f[m[1]] = Number(m[2]); });
    return { total: f.MemTotal || 0, used: (f.MemTotal || 0) - (f.MemAvailable || 0), swapTotal: f.SwapTotal || 0, swapUsed: (f.SwapTotal || 0) - (f.SwapFree || 0) };
}

function net(prev, devText, nowMs) {
    var rx = 0, tx = 0;
    String(devText || "").split("\n").forEach(function (l) {
        var m = /^\s*([^:\s]+):\s*(.+)$/.exec(l);
        if (!m || m[1] === "lo") return;
        var v = m[2].trim().split(/\s+/).map(Number);
        rx += v[0] || 0; tx += v[8] || 0;
    });
    var snap = { rx: rx, tx: tx, t: nowMs };
    if (!prev || nowMs <= prev.t) return { rx: 0, tx: 0, snap: snap };
    var dt = (nowMs - prev.t) / 1000;
    return { rx: Math.max(0, (rx - prev.rx) / dt), tx: Math.max(0, (tx - prev.tx) / dt), snap: snap };
}

function tempC(text) { var n = parseInt(String(text || "").trim(), 10); return isNaN(n) ? null : Math.round(n / 100) / 10; }
