.pragma library
// Flight Log (spec 5.3B): one timeline, stored as JSON lines, one file per month, 3 months kept.

var KINDS = ["notif", "commit", "agent", "drift", "focus", "quest", "journal", "system", "storage"];

function entry(kind, text, extra, nowMs) {
    var e = { t: nowMs, kind: KINDS.indexOf(kind) !== -1 ? kind : "system", text: String(text || "") };
    for (var k in (extra || {})) if (!(k in e)) e[k] = extra[k];
    return e;
}
function serialize(e) { return JSON.stringify(e); }

function parse(text) {
    var out = [];
    String(text || "").split("\n").forEach(function (l) {
        if (!l.trim()) return;
        try { var e = JSON.parse(l); if (e && typeof e.t === "number") out.push(e); } catch (err) { /* torn or bad line: skip */ }
    });
    return out;
}

function pad(n) { return (n < 10 ? "0" : "") + n; }
function monthFile(nowMs) { var d = new Date(nowMs); return "flightlog-" + d.getFullYear() + "-" + pad(d.getMonth() + 1) + ".jsonl"; }

// Log files older than the keep window (current month counts as one).
function expired(files, nowMs, keepMonths) {
    var d = new Date(nowMs), keep = keepMonths || 3, cur = d.getFullYear() * 12 + d.getMonth();
    return (files || []).filter(function (f) {
        var m = /^flightlog-(\d{4})-(\d{2})\.jsonl$/.exec(f);
        return m && cur - (Number(m[1]) * 12 + Number(m[2]) - 1) >= keep;
    });
}

// Today's list with one more; yesterday's leave it when the date has changed.
function add(entries, e) { return day(entries, e.t).concat([e]); }

function day(entries, nowMs) {
    var d = new Date(nowMs), start = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime(), end = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime();
    return (entries || []).filter(function (e) { return e.t >= start && e.t < end; }).sort(function (a, b) { return a.t - b.t; });
}
