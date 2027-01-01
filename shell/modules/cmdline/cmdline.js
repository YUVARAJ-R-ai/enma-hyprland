.pragma library
.import "../../core/js/find.js" as F
// One Command Line (spec 5.4B): what the input means, and how results rank.

var AGENTS = ["claude", "codex", "opencode", "gemini", "aider"];
var POWER = { lock: "lock", sleep: "sleep", suspend: "sleep", logout: "logout", "log out": "logout",
              reboot: "reboot", restart: "reboot", shutdown: "poweroff", "shut down": "poweroff", poweroff: "poweroff" };

function parse(raw) {
    var s = String(raw || "").trim(), l = s.toLowerCase();
    var m = /^(\w+)\s+([\s\S]+)$/.exec(s);
    if (m && AGENTS.indexOf(m[1].toLowerCase()) !== -1) return { type: "agent", agent: m[1].toLowerCase(), prompt: m[2].trim() };
    if (POWER[l]) return { type: "power", action: POWER[l] };
    var shot = /^shot(?:\s+(phone|ask|edit))?(?:\s+([\s\S]*))?$/i.exec(s);
    if (shot) return { type: "shot", mode: (shot[1] || "edit").toLowerCase(), arg: (shot[2] || "").trim() };
    var ph = /^phone\s+(screen|mirror|ring|send)(?:\s+([\s\S]*))?$/i.exec(s);
    if (ph) return { type: "phone", action: ph[1].toLowerCase() === "screen" ? "mirror" : ph[1].toLowerCase(), arg: (ph[2] || "").trim() };
    if (/^https?:\/\/\S+$/i.test(s)) return { type: "url", url: s };
    if (s.charAt(0) === "/") return { type: "file", q: s.substring(1).trim() };
    if (s.charAt(0) === ">") return { type: "clip", q: s.substring(1).trim() };
    return { type: "search", q: s };
}

// uses: how often each app was opened, by id. `strict` items (window titles) must contain the words.
function rank(items, query, max, uses) {
    var q = String(query || "").toLowerCase().trim();
    return (items || []).map(function (it) {
        var s = F.score(it.label, q);
        if (s < 0 && it.keywords) s = Math.min.apply(null, it.keywords.map(function (k) { var v = F.score(k, q); return v < 0 ? 99 : v + 1; }));
        return { it: it, s: s, n: (uses && uses[it.id]) || 0 };
    }).filter(function (x) { return x.s >= 0 && x.s < (x.it.strict ? 4 : 99); })
      .sort(function (a, b) { return (a.s - b.s) || (b.n - a.n) || (a.it.label.length - b.it.label.length) || (a.it.label < b.it.label ? -1 : 1); })
      .slice(0, max || 8).map(function (x) { return x.it; });
}

function settingsItems(manifests) {
    var out = [];
    (manifests || []).forEach(function (m) {
        var name = m.label || m.id;
        out.push({ label: name, sub: "Customization", kind: "setting", module: m.id });
        Object.keys(m.options || {}).forEach(function (k) {
            out.push({ label: name + " › " + (m.options[k].label || k), sub: "Customization", kind: "setting", module: m.id });
        });
    });
    return out;
}

// `cliphist list`: "<id>\t<preview>"
function clips(text) {
    return String(text || "").split("\n").filter(function (l) { return l.indexOf("\t") > 0; }).map(function (l) {
        var i = l.indexOf("\t");
        return { label: l.substring(i + 1), id: l.substring(0, i), kind: "clip" };
    });
}

function files(text, home) {
    return String(text || "").split("\n").filter(function (l) { return l; }).map(function (p) {
        var dir = p.substring(0, p.lastIndexOf("/")) || "/";
        if (home && dir.indexOf(home) === 0) dir = "~" + dir.substring(home.length);
        return { label: p.substring(p.lastIndexOf("/") + 1), sub: dir, path: p, kind: "file" };
    });
}

// ---- the drawer

// Everything the system offers, in the order the drawer shows it. `icon` is a 24x24 line drawing.
var CONTROLS = [
    { id: "quick", label: "Quick", kind: "control", bus: ["quick", "toggle"], keywords: ["wifi", "wi-fi", "network", "bluetooth", "sound", "volume", "brightness", "headset"], icon: "M2 8.5a15 15 0 0 1 20 0 M5 12.2a10.5 10.5 0 0 1 14 0 M8.3 15.8a5.5 5.5 0 0 1 7.4 0 M11.9 19.5h.2" },
    { id: "center", label: "Notifications", kind: "control", bus: ["center", "toggle"], keywords: ["messages", "alerts", "log"], icon: "M6 9a6 6 0 0 1 12 0c0 6 2.5 7.5 2.5 7.5h-17S6 15 6 9 M10 20a2.2 2.2 0 0 0 4 0" },
    { id: "menu", label: "Settings", kind: "control", bus: ["menu", "open"], keywords: ["customize", "options", "look"], icon: "M4 6h10 M18 6h2 M14 6a2 2 0 1 0 4 0a2 2 0 1 0-4 0 M4 12h3 M11 12h9 M7 12a2 2 0 1 0 4 0a2 2 0 1 0-4 0 M4 18h9 M17 18h3 M13 18a2 2 0 1 0 4 0a2 2 0 1 0-4 0" },
    { id: "display", label: "Projector", kind: "control", bus: ["display", "toggle"], keywords: ["screens", "monitor", "display", "duplicate", "extend", "presentation"], icon: "M2.5 4h19v12.5h-19z M8 20.5h8 M12 16.5v4" },
    { id: "sound", label: "Sound", kind: "control", bus: ["menu", "open", "sound"], keywords: ["volume", "microphone", "speakers", "headphones", "audio"], icon: "M4 9.5v5h3.5L12 18.5v-13L7.5 9.5z M15.5 9a4.2 4.2 0 0 1 0 6 M18 6.5a7.8 7.8 0 0 1 0 11" },
    { id: "helper", label: "Helper", kind: "control", agent: true, bus: ["shape", "page", "helper"], keywords: ["ai", "ask", "command", "code", "git", "error", "copilot"], icon: "M4 5h16v11h-8.5L7 20v-4H4z M8.5 9l2 1.7l-2 1.7 M13 12.4h3" },
    { id: "music", label: "Music", kind: "control", bus: ["music", "toggle"], keywords: ["song", "player", "spotify"], icon: "M9 18V5l11-2v13 M9 18a3 3 0 1 1-6 0a3 3 0 1 1 6 0 M20 16a3 3 0 1 1-6 0a3 3 0 1 1 6 0" },
    { id: "crew", label: "Agents", kind: "control", agent: true, bus: ["crew", "toggle"], keywords: ["orca", "claude", "crew"], icon: "M12 2.5L21.5 12L12 21.5L2.5 12z M12 8.5l3.5 3.5l-3.5 3.5l-3.5-3.5z" },
    { id: "hunter", label: "Quests", kind: "control", agent: true, bus: ["hunter", "toggle"], keywords: ["hunter", "level", "tasks"], icon: "M12 2.5a9.5 9.5 0 1 0 0 19a9.5 9.5 0 1 0 0-19 M12 7a5 5 0 1 0 0 10a5 5 0 1 0 0-10 M11.9 12h.2" },
    { id: "storehouse", label: "Storage", kind: "control", bus: ["storehouse", "toggle"], keywords: ["disk", "memory", "ram", "space", "cleanup"], icon: "M4 5.5c0-1.9 3.6-3 8-3s8 1.1 8 3s-3.6 3-8 3s-8-1.1-8-3z M4 5.5v13c0 1.9 3.6 3 8 3s8-1.1 8-3v-13 M4 12c0 1.9 3.6 3 8 3s8-1.1 8-3" },
    { id: "keys", label: "Keys", kind: "control", bus: ["keys", "toggle"], keywords: ["api", "secrets", "tokens", "zepher"], icon: "M7.5 11a4.5 4.5 0 1 0 0 9a4.5 4.5 0 1 0 0-9 M10.7 12.3L20 3 M16 7l3 3" },
    { id: "telemetry", label: "System", kind: "control", bus: ["telemetry", "toggle"], keywords: ["cpu", "battery", "temperature", "docker"], icon: "M2 12h4l3-8l5 16l3-8h5" },
    { id: "phone", label: "Phone", kind: "control", bus: ["phone", "toggle"], keywords: ["mobile", "kde connect"], icon: "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z M11 18.5h2" },
    { id: "mode", label: "Dark or light", kind: "control", bus: ["world", "mode"], keywords: ["night", "day", "theme", "mode"], icon: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18 M12 3v18 M12 7h6 M12 12h9 M12 17h6" },
    { id: "wartable", label: "Desktops", kind: "control", bus: ["wartable", "toggle"], keywords: ["overview", "workspaces", "windows"], icon: "M3 3h7.5v7.5H3z M13.5 3H21v7.5h-7.5z M3 13.5h7.5V21H3z M13.5 13.5H21V21h-7.5z" },
    { id: "cockpit", label: "Cockpit", kind: "control", bus: ["cockpit", "toggle"], keywords: ["drawing", "dials"], icon: "M4.6 18.5a9.5 9.5 0 1 1 14.8 0 M12 13l4.5-5 M10.8 13a1.2 1.2 0 1 0 2.4 0a1.2 1.2 0 1 0-2.4 0" },
    { id: "tray", label: "Tray", kind: "control", bus: ["tray", "toggle"], keywords: ["background apps"], icon: "M3 13l3-8h12l3 8v6H3z M3 13h5l1.5 3h5l1.5-3h5" },
    { id: "shot", label: "Screenshot", kind: "shot", mode: "edit", arg: "", keywords: ["capture"], icon: "M3 7h4l2-3h6l2 3h4v13H3z M12 9.2a3.8 3.8 0 1 0 0 7.6a3.8 3.8 0 1 0 0-7.6" },
    { id: "lock", label: "Lock", kind: "control", bus: ["gate", "lock"], keywords: [], icon: "M5 11h14v10H5z M8 11V7.5a4 4 0 0 1 8 0V11" },
    { id: "sleep", label: "Sleep", kind: "power", action: "sleep", icon: "M20.5 14A8.5 8.5 0 1 1 10 3.5a7 7 0 0 0 10.5 10.5z" },
    { id: "reboot", label: "Restart", kind: "power", action: "reboot", icon: "M20 12a8 8 0 1 1-2.5-5.8L20 8.5 M20 3.5v5h-5" },
    { id: "poweroff", label: "Shut down", kind: "power", action: "poweroff", icon: "M12 3v9 M6.5 6.8a8 8 0 1 0 11 0" }
];

// apps.json: { counts: { <app id>: times opened }, pinned: [ids], hidden: [ids] }
function readState(text) {
    var out = { counts: {}, pinned: [], hidden: [] }, v;
    try { v = JSON.parse(text); } catch (e) { return out; }
    if (!v || typeof v !== "object") return out;
    Object.keys(v.counts || {}).forEach(function (k) { if (typeof v.counts[k] === "number") out.counts[k] = v.counts[k]; });
    ["pinned", "hidden"].forEach(function (l) { if (Array.isArray(v[l])) out[l] = v[l].filter(function (id) { return typeof id === "string"; }); });
    return out;
}
function copy(s) { return { counts: Object.assign({}, s.counts), pinned: s.pinned.slice(), hidden: s.hidden.slice() }; }
function launched(s, id) { var o = copy(s); o.counts[id] = (o.counts[id] || 0) + 1; return o; }
function flip(s, list, id) {
    var o = copy(s), i = o[list].indexOf(id);
    if (i < 0) o[list].push(id); else o[list].splice(i, 1);
    return o;
}
// The row above all apps: pinned ones in the order they were pinned, then the most opened.
function top(apps, s, max) {
    var show = apps.filter(function (a) { return s.hidden.indexOf(a.id) < 0; });
    var pins = s.pinned.map(function (id) { return show.find(function (a) { return a.id === id; }); }).filter(Boolean);
    var rest = show.filter(function (a) { return s.counts[a.id] > 0 && s.pinned.indexOf(a.id) < 0; }).sort(function (a, b) { return s.counts[b.id] - s.counts[a.id]; });
    return pins.concat(rest).slice(0, max);
}

// Arrow keys across the drawer. zones, top to bottom: { id, n, cols, rows? }; `rows` = paged. sel: { zone, i } or null.
function move(sel, key, zones, page) {
    var live = zones.filter(function (z) { return z.n > 0; }), k = sel ? live.findIndex(function (z) { return z.id === sel.zone; }) : -1;
    if (k < 0) { var first = live.find(function (z) { return z.id === "used" || z.id === "apps"; }) || live[0]; return first ? { zone: first.id, i: first.rows ? page * first.cols * first.rows : 0 } : null; }
    var z = live[k], per = z.rows ? z.cols * z.rows : z.n, base = z.rows ? Math.floor(sel.i / per) * per : 0, end = Math.min(z.n, base + per), at = sel.i - base, col = at % z.cols;
    function go(zone, i) { return { zone: zone.id, i: i }; }
    if (key === "left") return go(z, z.rows && col === 0 ? (base ? sel.i - per + z.cols - 1 : sel.i) : Math.max(base, sel.i - 1));
    if (key === "right") return go(z, z.rows && col === z.cols - 1 ? (end < z.n ? Math.min(z.n - 1, sel.i + per - z.cols + 1) : sel.i) : Math.min(end - 1, sel.i + 1));
    function enter(n, fromBottom) {
        var c = Math.min(n.cols - 1, Math.floor((col + .5) / z.cols * n.cols)), b = n.rows ? page * n.cols * n.rows : 0;
        var lastRow = fromBottom ? Math.floor((n.n - 1) / n.cols) * n.cols : 0;
        return go(n, Math.min(n.n - 1, b + lastRow + c));
    }
    if (key === "down") {
        if (Math.floor(at / z.cols) < Math.floor((end - base - 1) / z.cols)) return go(z, Math.min(end - 1, sel.i + z.cols));
        return k + 1 < live.length ? enter(live[k + 1], false) : sel;
    }
    if (at >= z.cols) return go(z, sel.i - z.cols);
    return k > 0 ? enter(live[k - 1], true) : sel;
}
