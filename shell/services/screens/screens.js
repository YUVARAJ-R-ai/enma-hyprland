.pragma library
// What is plugged in, and the Hyprland `monitor` lines for each way of using it. `list` is `hyprctl monitors all -j`.

var MODES = [
    { id: "duplicate", label: "Duplicate", hint: "The same picture on both" },
    { id: "extend", label: "Extend", hint: "The projector is extra room" },
    { id: "projector", label: "Projector only", hint: "The laptop screen goes dark" },
    { id: "laptop", label: "Laptop only", hint: "Nothing on the projector" }
];
var SIDES = ["right", "left", "above"];

function read(text) {
    var v;
    try { v = JSON.parse(text); } catch (e) { return null; }
    // Names and numbers end up in a command: anything that does not look like one is left out.
    return !Array.isArray(v) ? null : v.filter(function (m) { return m && /^[A-Za-z0-9_-]+$/.test(m.name) && m.name !== "FALLBACK"; });
}
// The laptop's own panel; on a computer without one, the screen that was there first.
function own(list) { return list.find(function (m) { return /^(eDP|LVDS|DSI)/.test(m.name); }) || list.slice().sort(function (a, b) { return a.id - b.id; })[0] || null; }
// shortcut: the choices are about one projector, a third screen just extends; ask per screen if the owner ever has two.
function other(list) { var o = own(list); return list.find(function (m) { return m !== o; }) || null; }
function title(m) {
    if (!m) return "";
    if (/^(eDP|LVDS|DSI)/.test(m.name)) return "Laptop screen";
    var t = [m.make, m.model].filter(function (s) { return s && !/unknown/i.test(s) && !/^0x/i.test(s); }).join(" ").trim();
    return t || "Second screen (" + m.name + ")";
}
function key(m) { return m ? [m.make, m.model, m.serial].join("|") : ""; }
function mode(list) {
    var a = own(list), b = other(list);
    if (!a || !b) return "";
    if (b.disabled) return "laptop";
    if (a.disabled) return "projector";
    return b.mirrorOf && b.mirrorOf !== "none" ? "duplicate" : "extend";
}
// The sharpest sizes a screen offers, each once with its fastest rate: ["1920x1080@60.00", ...]
function sizes(m, most) {
    var best = {};
    ((m && m.availableModes) || []).forEach(function (s) {
        var r = /^(\d+)x(\d+)@([\d.]+)Hz$/.exec(s);
        if (r && (!best[r[1] + "x" + r[2]] || Number(r[3]) > best[r[1] + "x" + r[2]].hz)) best[r[1] + "x" + r[2]] = { hz: Number(r[3]), area: r[1] * r[2], at: r[1] + "x" + r[2] + "@" + r[3] };
    });
    return Object.keys(best).map(function (k) { return best[k]; }).sort(function (a, b) { return b.area - a.area; }).slice(0, most || 5).map(function (b) { return b.at; });
}
function resOf(m, pref) {
    if (pref && /^\d+x\d+@[\d.]+$/.test(pref.size || "")) return pref.size;
    return null;
}
function scaleOf(pref, or) { var s = Number(pref && pref.scale); return s >= .5 && s <= 3 ? s : or; }
// The lines for a mode. `prefs`: { own: {size, scale}, other: {size, scale, side} }.
function lines(list, want, prefs) {
    var a = own(list), b = other(list), p = prefs || {};
    if (!a) return [];
    // The laptop keeps the size it has: its current one is known to work.
    var mine = resOf(a, p.own) || (a.width > 0 ? a.width + "x" + a.height + "@" + Number(a.refreshRate).toFixed(2) : "preferred");
    var A = a.name + "," + mine + ",0x0," + scaleOf(p.own, a.scale > 0 ? a.scale : 1);
    if (!b) return [A];
    var side = { left: "auto-left", above: "auto-up" }[(p.other || {}).side] || "auto-right";
    var size = resOf(b, p.other) || "preferred", big = parseInt(size) || (sizes(b, 1)[0] ? parseInt(sizes(b, 1)[0]) : b.width);
    var scale = scaleOf(p.other, big >= 3000 ? 2 : 1);   // never "auto": projectors report made-up sizes
    if (want === "duplicate") return [A, b.name + "," + size + ",auto,1,mirror," + a.name];
    if (want === "projector") return [b.name + "," + size + ",0x0," + scale, a.name + ",disable"];   // the projector first: never a moment without a screen
    if (want === "laptop") return [A, b.name + ",disable"];
    return [A, b.name + "," + size + "," + side + "," + scale];
}
function batch(lines) { return lines.map(function (l) { return "keyword monitor " + l; }).join(" ; "); }
// After a screen was unplugged: its rule must not stay (a mirror or "off" would meet it next time), and the laptop must light up.
function unplugged(list, gone) {
    var a = own(list), out = [];
    if (a && a.disabled) out = lines([a], "", {});
    return /^[A-Za-z0-9_-]+$/.test(gone || "") ? out.concat([gone + ",preferred,auto,1"]) : out;
}
