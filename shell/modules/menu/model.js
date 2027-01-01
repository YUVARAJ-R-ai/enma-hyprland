.pragma library
// Customization menu rows, built only from manifests + resolved settings + status.

// Set elsewhere: the world's cards and buttons.
var HIDDEN = { "world.current": true, "world.mode": true, "world.picture": true };

function rows(manifests, resolved, status) {
    var mods = (resolved && resolved.modules) || {};
    var st = status || {};
    return (manifests || []).slice().sort(function (a, b) { return a.id < b.id ? -1 : a.id > b.id ? 1 : 0; })
        .map(function (m) {
            var r = mods[m.id] || {};
            var opts = m.options || {};
            var values = r.options || {};
            var s = st[m.id] || { state: "unknown", error: "" };
            return {
                id: m.id,
                label: m.label || m.id,
                enabled: r.enabled !== undefined ? r.enabled : true,
                canDisable: m.id !== "menu",   // the menu can't switch itself off: no way back without a terminal
                variant: r.variant || m.default,
                variants: Object.keys(m.variants).sort(),
                state: s.state,
                error: s.error || "",
                options: Object.keys(opts).filter(function (k) { return HIDDEN[m.id + "." + k] !== true; }).map(function (k) {
                    var o = opts[k];
                    return {
                        key: k,
                        type: o.type,
                        label: o.label || k,
                        value: k in values ? values[k] : o.default,
                        choices: o.choices || [],
                        min: o.min, max: o.max, step: o.step || 1, unit: o.unit || "",
                        rebuild: o.rebuild === true
                    };
                })
            };
        });
}

// A number the owner stepped to, kept inside its range.
function stepped(o, by) { return Math.max(o.min === undefined ? -1e9 : o.min, Math.min(o.max === undefined ? 1e9 : o.max, o.value + by * (o.step || 1))); }

function parseList(text) {
    return String(text).split(",").map(function (s) { return s.trim(); }).filter(function (s) { return s.length > 0; });
}

function formatList(list) { return (list || []).join(", "); }

// Whole integers only; null for anything else.
function parseInt(text) {
    var t = String(text).trim();
    return /^-?\d+$/.test(t) ? Number(t) : null;
}

// Sidebar: pages with plain names. `ids` are modules; anything new lands in "More" by itself.
var PAGES = [
    { id: "worlds", label: "Worlds", hint: "Pick a world; everything follows", ids: ["world", "wallpaper"] },
    { id: "apps", label: "Apps", hint: "How each app follows the world", ids: [] },
    { id: "look", label: "Windows", hint: "Space, frames, corners and movement", ids: ["motion", "frames", "roll", "wartable", "stamp", "kitty"] },
    { id: "panels", label: "Dock and panels", hint: "What sits on the screen", ids: ["shape", "bar", "cockpit", "cmdline", "osd", "tray", "quick", "menu"] },
    { id: "sound", label: "Sound and microphone", hint: "Where sound comes out, and what hears you", own: true, words: ["volume", "speakers", "headphones", "earphones", "bluetooth", "jack", "mute", "audio"], ids: [] },
    { id: "screens", label: "Screens and projector", hint: "Duplicate, extend, size and place", own: true, words: ["display", "monitor", "duplicate", "extend", "mirror", "resolution", "presentation"], ids: ["display"] },
    { id: "media", label: "Music and video", hint: "Your videos and what you played", ids: ["music"] },
    { id: "notices", label: "Notifications", hint: "What may speak up, and how", ids: ["notify", "center", "personality"] },
    { id: "work", label: "Agents and quests", hint: "Your agents, your day", ids: ["hunter", "crew", "agents", "home", "abort"] },
    { id: "safety", label: "Lock, phone and keys", hint: "The lock screen, your phone, your keys", ids: ["gate", "phone", "keys"] },
    { id: "computer", label: "Computer", hint: "Disk, memory, evenings", ids: ["pomodoro", "nightwatch", "storehouse", "telemetry", "warm"] }
];

// -> [{ id, label, hint, rows }]; pages without anything to show are left out.
function pages(rows) {
    var used = {};
    var out = PAGES.map(function (p) {
        var mine = p.ids.map(function (id) { used[id] = true; return rows.find(function (r) { return r.id === id; }); }).filter(Boolean);
        return { id: p.id, label: p.label, hint: p.hint, own: p.own === true, words: p.words || [], rows: mine };
    }).filter(function (p) { return p.rows.length || p.own || p.id === "worlds" || p.id === "apps"; });
    var rest = rows.filter(function (r) { return !used[r.id]; });
    if (rest.length) out.push({ id: "more", label: "More", hint: "Everything else", rows: rest });
    return out;
}

// The page a target (page id or module id) belongs to.
function pageOf(all, target) {
    return all.find(function (p) { return p.id === target; }) || all.find(function (p) { return p.rows.some(function (r) { return r.id === target; }); }) || all[0];
}

// Everything whose words start with, or contain, what was typed. -> [{ title, sub, target, world }]
function search(all, worlds, apps, text) {
    var t = String(text).trim().toLowerCase(), hits = [];
    if (!t) return hits;
    function add(title, sub, target, world) {
        var at = title.toLowerCase().indexOf(t);
        if (at < 0) return;
        hits.push({ title: title, sub: sub, target: target, world: world || "", rank: at === 0 ? 0 : title.charAt(at - 1) === " " ? 1 : 2 });
    }
    worlds.forEach(function (w) { add(w.name, "Switch to this world", "worlds", w.id); });
    all.forEach(function (p) {
        var n = hits.length;
        add(p.label, p.hint, p.id);
        var w = hits.length === n && (p.words || []).find(function (x) { return x.indexOf(t) === 0; });
        if (w) hits.push({ title: p.label, sub: p.hint, target: p.id, world: "", rank: 0 });
        p.rows.forEach(function (r) {
            add(r.label, p.label, r.id);
            r.options.forEach(function (o) { add(o.label, r.label, r.id); });
        });
    });
    apps.forEach(function (a) { add(a.name, a.note, "apps"); });
    return hits.sort(function (a, b) { return a.rank - b.rank; }).slice(0, 12);
}
