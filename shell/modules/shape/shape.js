.pragma library
.import "../../core/js/find.js" as F
// The living shape's decisions, without drawing: what the small shape says, what the search finds, which quest today has.

// ms to open, from the approved mockup; the suit and the horns overlap many short pieces.
var OPEN = { suit: 1260, plates: 1000, wash: 640, parchment: 700, web: 640, poster: 520, ink: 700 };
// ms until the words appear (typing works from the first moment)
var WORDS = { suit: 640, plates: 480, wash: 320, parchment: 350, web: 320, poster: 260, ink: 330 };

// One short status, most urgent first. s: { needs, battery: {pct, discharging}, timer: {text, waiting}, quest, song, date }
function status(s) {
    if (s.needs > 0) return { kind: "ask", text: s.needs + " waiting" };
    if (s.battery && s.battery.discharging && s.battery.pct <= 15) return { kind: "battery", text: "Battery " + s.battery.pct + "%" };
    if (s.timer && s.timer.text && !s.timer.waiting) return { kind: "timer", text: s.timer.text };
    if (s.quest) return { kind: "quest", text: s.quest };
    if (s.song) return { kind: "music", text: s.song };
    if (s.timer && s.timer.text) return { kind: "timer", text: s.timer.text };
    return { kind: "date", text: s.date || "" };
}

function score(label, q) { var s = F.score(label, q); return s > 3 ? -1 : s; }   // the dock wants real words, not loose letters
// items: [{ label, also: [other words], kind }]. Open windows win a tie, so "switch" comes before "open again".
function search(items, query, max) {
    var q = String(query || "").toLowerCase().trim();
    if (!q) return items.filter(function (i) { return i.kind === "window" || i.kind === "world"; }).slice(0, max);
    return items.map(function (it, n) {
        var best = score(it.label, q);
        (it.also || []).forEach(function (w) { var s = score(w, q); if (s >= 0 && (best < 0 || s + .5 < best)) best = s + .5; });
        return { it: it, s: best, n: n };
    }).filter(function (x) { return x.s >= 0; })
      .sort(function (a, b) { return a.s - b.s || (b.it.kind === "window") - (a.it.kind === "window") || a.it.label.length - b.it.label.length || a.n - b.n; })
      .slice(0, max).map(function (x) { return x.it; });
}

// The day changes at 5 in the morning, so working late doesn't bring tomorrow's quest.
function day(date) {
    var d = new Date(date.getTime() - 5 * 3600000);
    function two(n) { return (n < 10 ? "0" : "") + n; }
    return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate());
}

// Today's one quest: { quest, offer }. saved: { day, id, title, state: offered|started|later|done } or null.
// quests: the open ones, or null when Hunter can't be reached. Never a count of what was missed: a new day takes the first open quest.
function today(saved, quests, key) {
    var same = saved && saved.day === key;
    if (same && saved.state === "done") return { quest: null, offer: false };
    var open = quests || [], kept = same ? open.filter(function (q) { return q.id === saved.id; })[0] : null;
    if (same && !quests) return { quest: { id: saved.id, title: saved.title }, offer: false }; 
    var q = kept || open[0] || null;
    return { quest: q ? { id: q.id, title: q.title } : null, offer: !!q && !same };
}

function reasonLine(now, quest, reason) {
    return JSON.stringify({ t: now.toISOString(), quest: quest.id, title: quest.title, reason: String(reason).trim().slice(0, 300) }) + "\n";
}

// The menu's tabs. Home is always there; the owner can hide the others.
function pages(o) {
    return [["home", "Home"], ["media", "Music and video"], ["desktops", "Desktops"], ["computer", "Computer"], ["helper", "Helper"]]
        .filter(function (p) { return p[0] === "home" || o[p[0]] !== false; }).map(function (p) { return { id: p[0], label: p[1] }; });
}

function weekdays(monday) { var d = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]; return monday ? d.slice(1).concat(d[0]) : d; }
// Six weeks around the month `first` is the first day of.
function month(first, now, monday) {
    var lead = (first.getDay() + (monday ? 6 : 0)) % 7, out = [];
    for (var i = 0; i < 42; i++) {
        var d = new Date(first.getFullYear(), first.getMonth(), 1 - lead + i);
        out.push({ day: d.getDate(), inside: d.getMonth() === first.getMonth(), today: d.toDateString() === now.toDateString() });
    }
    return out;
}

// Open windows as parts (0..1) of the desktop they are on. list: [{ address, title, handle, ipc: Hyprland's description }]
// w, h: the screen's size. shortcut: one screen, like the shape itself.
function windows(list, w, h) {
    function in01(v) { return Math.max(0, Math.min(1, v)); }
    return list.filter(function (t) { return t.ipc && t.ipc.at && t.ipc.size && t.ipc.workspace && t.ipc.workspace.id > 0; }).map(function (t) {
        var x = in01(t.ipc.at[0] / w), y = in01(t.ipc.at[1] / h);
        return { address: String(t.address).replace(/^0x/, ""), title: t.title || "Window", handle: t.handle, cls: t.ipc.class || "", desk: t.ipc.workspace.id, floating: !!t.ipc.floating,
                 x: x, y: y, w: Math.min(1 - x, t.ipc.size[0] / w), h: Math.min(1 - y, t.ipc.size[1] / h) };
    });
}

// The desktops in order, the one on screen marked; it counts even while it is empty.
function desks(ids, here) {
    var all = ids.filter(function (i) { return i > 0; });
    if (here > 0 && all.indexOf(here) < 0) all.push(here);
    return all.sort(function (a, b) { return a - b; }).map(function (i) { return { id: i, on: i === here }; });
}

// Is a window in the shape's place? windows: Hyprland's own descriptions (`hyprctl clients`); place in the same coordinates.
function covered(windows, workspace, special, place) {
    return windows.some(function (w) {
        if (!w || !w.at || !w.size || !w.workspace || w.mapped === false || w.hidden) return false;
        if (w.workspace.id !== workspace && !w.pinned && !(special && w.workspace.name === special)) return false;
        return w.at[0] < place.x + place.width && w.at[0] + w.size[0] > place.x && w.at[1] < place.y + place.height && w.at[1] + w.size[1] > place.y;
    });
}
