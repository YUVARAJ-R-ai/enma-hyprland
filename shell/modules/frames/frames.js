.pragma library
// Which windows get a flourish, and where a dragged window will land. Rects are Hyprland's global logical px.

var SMALLEST = 200;   // dialogs below this open quietly
var MOST = 3;         // more windows than this at once (login, a restored session) open quietly

function rect(c) {
    return c && Array.isArray(c.at) && Array.isArray(c.size) ? { x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1] } : null;
}

// c: one entry of `hyprctl clients`; shown: ids of the workspaces on screen. -> rect or null
function opening(c, shown, playing) {
    var r = rect(c);
    if (!r || r.w < SMALLEST || r.h < SMALLEST || playing >= MOST) return null;
    if (c.hidden || c.mapped === false || c.fullscreen > 0 || !c.workspace || shown.indexOf(c.workspace.id) < 0) return null;
    return r;
}

// Hyprland's dwindle layout splits the tile under the pointer along its longer side, and the dropped
// window takes the half the pointer is in. gap: space between two windows. -> rect or null
function landing(clients, shown, p, gap) {
    var t = null;
    (clients || []).forEach(function (c) {
        var r = rect(c);
        if (!t && r && !c.floating && !c.hidden && c.mapped !== false && !c.fullscreen && c.workspace && shown.indexOf(c.workspace.id) >= 0
            && p.x >= r.x - gap / 2 && p.x < r.x + r.w + gap / 2 && p.y >= r.y - gap / 2 && p.y < r.y + r.h + gap / 2) t = r;
    });
    if (!t) return null;
    if (t.w > t.h) {
        var w = (t.w - gap) / 2;
        return { x: p.x < t.x + t.w / 2 ? t.x : t.x + t.w - w, y: t.y, w: w, h: t.h };
    }
    var h = (t.h - gap) / 2;
    return { x: t.x, y: p.y < t.y + t.h / 2 ? t.y : t.y + t.h - h, w: t.w, h: h };
}

function same(a, b) { return a === b || (!!a && !!b && a.x === b.x && a.y === b.y && a.w === b.w && a.h === b.h); }
