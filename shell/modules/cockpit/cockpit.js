.pragma library
// What the cockpit says: the old Japanese hour, agent cards, gauges, and the one sentence about what needs you.

var HOURS = "子丑寅卯辰巳午未申酉戌亥";
var ANIMALS = ["Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Boar"];
function hour(h) { var k = Math.floor((h + 1) % 24 / 2); return { kanji: HOURS[k], animal: ANIMALS[k] }; }

function plural(n, one) { return n + " " + one + (n === 1 ? "" : "s"); }
function duration(sec, long) {
    var m = Math.max(1, Math.round(sec / 60)), h = Math.floor(m / 60), r = m % 60;
    if (long) return (h ? plural(h, "hour") : "") + (h && r ? " " : "") + (r ? plural(r, "minute") : "");
    return (h ? h + " h" : "") + (h && r ? " " : "") + (r ? r + " min" : "");
}
function gb(bytes) { var v = bytes / 1073741824; return v >= 10 ? String(Math.round(v)) : v.toFixed(1); }

// b = { present, level 0..1, charging, full, toEmpty s, toFull s }. short: dial and strokes; title + rest: the candle.
function battery(b) {
    var pct = Math.round(b.level * 100) + "%";
    if (!b.present) return { f: 1, short: "On mains power", title: "Mains power", rest: "no battery here" };
    if (b.full) return { f: b.level, short: "Battery full", title: "Battery full", rest: "and plugged in" };
    if (b.charging) return { f: b.level, short: b.toFull > 0 ? "Full in " + duration(b.toFull) : "Charging, " + pct,
                             title: pct + " and charging", rest: b.toFull > 0 ? "full in " + duration(b.toFull, true) : "plugged in" };
    if (b.toEmpty > 0) return { f: b.level, short: duration(b.toEmpty) + " of battery", title: duration(b.toEmpty, true), rest: "of battery, " + pct };
    return { f: b.level, short: pct + " battery", title: pct, rest: "of battery" };
}
function memory(m) {   // kB
    return m.total ? { f: m.used / m.total, short: "Memory " + (m.used / 1048576).toFixed(1) + " of " + Math.round(m.total / 1048576) + " GB" } : { f: 0, short: "Memory unknown" };
}
function disk(d) {   // the fullest disk
    if (!d) return { f: 0, short: "Disk unknown" };
    var name = d.mount.split("/").pop();
    return { f: d.pct, short: "Disk " + gb(d.avail) + " GB free" + (name ? " on " + name : "") };
}

// One card per project, the one that needs you first. `handle` is the agent a click goes to.
var ORDER = ["needs", "working", "finished", "idle"];
function cards(groups, now) {
    return (groups || []).map(function (g) {
        var m = g.members.slice().sort(function (a, b) { return ORDER.indexOf(a.state) - ORDER.indexOf(b.state); }), top = m[0];
        var same = m.filter(function (x) { return x.state === top.state; }).length, text;
        if (top.state === "needs") text = same > 1 ? same + " agents need an answer" : "Needs an answer from you";
        else if (top.state === "working") text = same > 1 ? same + " agents working" : top.since && now - top.since >= 60000 ? "Working for " + duration((now - top.since) / 1000, true) : "Working";
        else if (top.state === "finished") text = same > 1 ? same + " agents finished" : "Finished";
        else text = "Nothing running";
        return { name: g.project, state: top.state, text: text, handle: top.handle, waiting: top.state === "needs" ? same : 0 };
    }).sort(function (a, b) { return ORDER.indexOf(a.state) - ORDER.indexOf(b.state); });
}

// The world's own way of saying that one project waits for one answer.
var VOICE = {
    suit: function (n) { return n + " needs one answer. Nothing else needs you."; },
    wash: function (n) { return "One question stands between " + n + " and done."; },
    parchment: function (n, others) { return n + " has asked a question." + (others ? " The " + (others > 1 ? "others" : "other") + " can wait." : ""); },
    plates: function (n) { return n + " is stuck on one choice, and it is yours to make."; },
    web: function (n) { return n + " is hanging by one question."; },
    poster: function (n) { return n + " is wanted for one answer."; }
};
// i = { cards, asks: agent asking for the desktop or "", battery, disk, diskLevel, quests, voice }
function say(i) {
    var need = i.cards.filter(function (c) { return c.waiting; }), n = need.reduce(function (a, c) { return a + c.waiting; }, 0);
    if (i.asks) return i.asks + " asks to use your desktop.";
    if (n === 1) return (VOICE[i.voice] || function (x) { return x + " needs an answer from you."; })(need[0].name, i.cards.length - 1);
    if (n > 1) return n + " agents need an answer. Start with " + need[0].name + ".";
    if (i.battery.present && !i.battery.charging && !i.battery.full && i.battery.level <= 0.15) return "The battery is at " + Math.round(i.battery.level * 100) + "%. Plug in soon.";
    if (i.disk && i.diskLevel === "crit") return "The disk is almost full: " + gb(i.disk.avail) + " GB left.";
    if (i.quests > 0) return "No agent needs you. " + plural(i.quests, "quest") + (i.quests === 1 ? " is" : " are") + " still open.";
    return "Nothing needs you right now.";
}

// The owner's main apps; the first desktop entry that is installed wins, missing ones are left out.
var APPS = [["Orca", ["orca"]], ["Chrome", ["google-chrome", "com.google.Chrome"]], ["Terminal", ["kitty"]], ["Files", ["dev.noctalia.luciole", "thunar"]],
            ["Spotify", ["spotify"]], ["Obsidian", ["obsidian"]]];
function apps(entries) {
    var by = {};
    (entries || []).forEach(function (e) { by[e.id] = e; });
    return APPS.map(function (a) { var id = a[1].filter(function (x) { return by[x]; })[0]; return id ? { label: a[0], entry: by[id] } : null; }).filter(function (a) { return a; });
}

// True when Hyprland itself waits (a long-press bind, cancelled by any other key) before it sends "summon".
function longPress(bindsJson) {
    try { return JSON.parse(bindsJson).some(function (b) { return b.arg === "os-rise:summon" && b.longPress; }); } catch (e) { return false; }
}
