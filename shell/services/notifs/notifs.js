.pragma library
// Notification routing (spec 5.2/5.3): who sent it, how it's delivered, how the Ledger groups it.

var DEFAULT_RULES = {
    agentApps: ["orca", "claude", "codex", "opencode", "gemini", "os-rise-agents"],
    peopleApps: ["kde connect", "kdeconnect", "telegram", "whatsapp", "signal", "discord", "element", "thunderbird", "evolution", "messages"],
    urgentPeople: []
};
var DEFAULT_STYLES = { app: "raven", person: "raven", agent: "raven" };

function lower(s) { return String(s || "").toLowerCase(); }
function hasAny(list, s) { return (list || []).some(function (x) { return x && s.indexOf(lower(x)) !== -1; }); }

// -> { kind: "agent"|"quest"|"person"|"app", urgent: bool }
function classify(n, rules) {
    var r = rules || DEFAULT_RULES, app = lower(n.appName), text = lower(n.summary) + " " + lower(n.body);
    var hint = n.hints && n.hints["x-os-rise-kind"];
    var kind = hint === "quest" || hint === "agent" ? hint
        : (r.agentApps || []).indexOf(app) !== -1 ? "agent"
        : (r.peopleApps || []).indexOf(app) !== -1 ? "person" : "app";
    var urgent = n.urgency === 2
        || (kind === "person" && hasAny(r.urgentPeople, text))
        || (kind === "agent" && /needs|input|permission|approv|failed|error/.test(text));
    return { kind: kind, urgent: urgent };
}

// Raven Roost holds non-urgent mail while focused (or in Do Not Disturb) until the next break.
function route(c, styles, ctx) {
    var s = styles || DEFAULT_STYLES;
    if (ctx.dnd && !c.urgent) return { style: "raven", hold: true };
    var agentish = c.kind === "agent" || c.kind === "quest";
    // Loadout agent behaviour: quiet = a whisper, held = waits with the ravens. Urgent still interrupts.
    if (agentish && !c.urgent && ctx.agentMode === "held") return { style: "raven", hold: true };
    if (agentish && !c.urgent && ctx.agentMode === "quiet") return { style: "whisper", hold: false };
    var style = agentish ? s.agent : c.kind === "person" ? s.person : s.app;
    return { style: style, hold: style === "raven" && !agentish && !c.urgent && !!ctx.focused };
}

// Which window a notification came from, as a Hyprland rule: by desktop file or app name ("Google Chrome" is google-chrome).
function windowRule(appName, desktopEntry) {
    var names = [];
    [desktopEntry, appName].forEach(function (n) {
        n = String(n || "").trim();
        [n, n.replace(/\s+/g, "-")].forEach(function (x) { if (x && names.indexOf(x) < 0) names.push(x); });
    });
    return names.length ? "class:(?i)^(" + names.map(function (n) { return n.replace(/[^\w -]/g, "."); }).join("|") + ")$" : "";
}

// One scroll for everything held: grouped by sender in arrival order.
function scroll(held) {
    var order = [], by = {};
    (held || []).forEach(function (n) {
        var who = n.appName || "Unknown";
        if (!by[who]) { by[who] = { who: who, count: 0, latest: "" }; order.push(who); }
        by[who].count++; by[who].latest = n.summary || "";
    });
    return { count: (held || []).length, lines: order.map(function (w) { return by[w]; }) };
}

function groupsOf(items) {
    var by = {};
    items.forEach(function (n) {
        var k = n.appName || "Unknown";
        if (!by[k]) by[k] = { name: k, count: 0, latest: 0, items: [] };
        by[k].count++; by[k].latest = Math.max(by[k].latest, n.t || 0); by[k].items.push(n);
    });
    return Object.keys(by).map(function (k) { return by[k]; }).sort(function (a, b) { return b.latest - a.latest; });
}

// Ledger: people, crew (agents + quests) and realm (apps, muted and only counted).
function ledger(history) {
    var h = history || [];
    var realm = h.filter(function (n) { return n.kind === "app"; });
    return {
        people: groupsOf(h.filter(function (n) { return n.kind === "person"; })),
        crew: groupsOf(h.filter(function (n) { return n.kind === "agent" || n.kind === "quest"; })),
        realm: groupsOf(realm),
        muted: realm.length
    };
}

function count(groups) { return groups.reduce(function (a, g) { return a + g.count; }, 0); }

// Plain summary: the offline fallback when no summary model is configured.
function summaryLine(l) {
    var parts = [], p = count(l.people), c = count(l.crew);
    if (p) parts.push(p + " from people");
    if (c) parts.push(c + " from the crew");
    if (l.muted) parts.push(l.muted + " from the realm (muted)");
    return parts.length ? parts.join(" · ") : "Nothing waiting.";
}
