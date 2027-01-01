.pragma library
// Zepher's answers in the panel's words. The contract is Zepher's docs/os-rise-integration.md, version 1.

var NAME = /^[A-Za-z_][A-Za-z0-9_]*$/;
var AGENTS = ["claude", "codex", "cursor", "gemini"];

// A list inside a Repeater's modelData is Qt's own kind, for which Array.isArray says no.
function array(v) { return v && typeof v === "object" && typeof v.length === "number" ? Array.prototype.slice.call(v) : []; }
function list(v) { return array(v).filter(function (x) { return x && typeof x === "object"; }); }
function words(v) { return array(v).filter(function (x) { return typeof x === "string"; }); }
function str(v) { return typeof v === "string" ? v : ""; }

// How a command ended -> { ok, data } or { ok: false, code, text, retry }. `code` decides, never the text.
function read(end) {
    function no(code, text, retry) { return { ok: false, code: code, text: text, retry: retry === true }; }
    if (end.late) return no("slow", "Zepher did not answer.", true);
    if (end.crashed) return no("crash", "Zepher stopped unexpectedly.", true);
    if (end.exit === 126 || end.exit === 127) return no("missing", "Zepher is not installed.");
    if (end.exit === 1 && !end.out.trim()) return no("old", "Update Zepher.");
    var a = null;
    try { a = JSON.parse(end.out); } catch (e) { }
    if (!a || typeof a !== "object" || Array.isArray(a)) return no("bad", "Zepher's answer could not be read.", true);
    if (a.version !== 1) return no("version", "Update OS Rise.");
    if (a.ok === true) return { ok: true, data: a };
    var e = a.error || {};
    return no(str(e.code) || "unexpected", str(e.message) || "Zepher could not do that.", true);
}

function id(k) { return k.scope + "/" + (k.projectId || "") + "/" + k.name; }
function where(scope, projectId) { return scope === "project" ? ["--project", projectId] : ["--global"]; }

// -> [{ id, name, note, keys }]: the global ones first, then each project that has any.
function groups(data) {
    var keys = list(data && data.keys).filter(function (k) { return NAME.test(str(k.name)) && (k.scope === "global" || str(k.projectId)); });
    var projects = list(data && data.projects).filter(function (p) { return str(p.id); });
    var out = [{ id: "", name: "Everywhere", note: "", keys: keys.filter(function (k) { return k.scope === "global"; }) }];
    projects.forEach(function (p) { out.push({ id: p.id, name: str(p.name) || "Project", note: words(p.folders)[0] || "", keys: [] }); });
    keys.forEach(function (k) {
        if (k.scope === "global") return;
        var g = out.find(function (x) { return x.id === k.projectId; });
        if (!g) out.push(g = { id: k.projectId, name: str(k.project) || "Project", note: "", keys: [] });
        g.keys.push(k);
    });
    return out;
}

function age(days) { return typeof days !== "number" ? "" : days < 1 ? "New today" : days === 1 ? "1 day old" : Math.floor(days) + " days old"; }
function who(agents) {
    var a = words(agents);
    return a.indexOf("all") >= 0 ? "for every agent" : a.length ? "for " + a.join(", ") : "only for you";
}
// The agents to offer: the usual ones and any this key already has.
function known(agents) { return AGENTS.concat(words(agents).filter(function (a) { return a !== "all" && AGENTS.indexOf(a) < 0; })); }
// What `--agents` becomes when one is switched.
function switched(agents, name) {
    var a = words(agents);
    if (name === "all" || name === "none") return name;
    if (a.indexOf("all") >= 0) return name;
    a = a.indexOf(name) >= 0 ? a.filter(function (x) { return x !== name; }) : a.concat([name]);
    return a.length ? a.join(",") : "none";
}

// What the state means for the panel. `write`: a value can be saved now. `edit`: a key can be removed or given to agents.
function state(status) {
    var s = str(status && status.state);
    return {
        unlocked: { write: true, edit: true, text: "" },
        not_set_up: { setup: true, text: "Your keys can live in one locked place instead of plain files." },
        locked: { edit: true, text: "Unlock your keyring to add or change keys." },
        main_key_missing: { text: "The main key is gone from this computer. Restore your backup in a terminal:", command: "zepher key restore <file>" },
        keyring_unavailable: { edit: true, text: "Keyring not running. Log in to your desktop again to add or change keys." }
    }[s] || { text: s ? "Zepher is in a state this panel doesn't know. Update OS Rise." : "" };
}

// -> [{ text, command }], for things to put right.
function warnings(status) {
    var out = [], s = status || {}, b = s.backup || {};
    if (!s.state || s.state === "not_set_up") return out;
    if (!b.madeAt) out.push({ text: "No backup yet. Without one, a lost main key means lost keys.", command: "zepher key backup ~/zepher-keys.age" });
    else if (b.outOfDate === true) out.push({ text: "Your backup is older than your keys.", command: "zepher key backup ~/zepher-keys.age" });
    list(s.plainKeys).forEach(function (p) { out.push({ text: (p.count === 1 ? "1 plain key" : (Number(p.count) || "Some") + " plain keys") + " in " + str(p.file), command: "cd " + quoted(str(p.file).replace(/\/[^\/]*$/, "")) + " && zepher key import " + quoted(str(p.file).replace(/^.*\//, "")) }); });
    var old = list(s.oldKeys).map(function (k) { return str(k.name) + (typeof k.ageDays === "number" ? " (" + k.ageDays + " days)" : ""); });
    if (old.length) out.push({ text: "Older than " + (Number(s.oldAfterDays) || 90) + " days, time for a new one: " + old.join(", "), command: "" });
    list(s.vaults).forEach(function (v) {
        out.push({ text: (str(v.project) || "A project") + ": " + (str(v.problem) || "the team vault is out of date" + (words(v.outOfDate).length ? " (" + words(v.outOfDate).join(", ") + ")" : "")), command: "" });
    });
    return out;
}

function quoted(s) { return /^[\w@%+=:,.\/-]+$/.test(s) ? s : "'" + s.replace(/'/g, "'\\''") + "'"; }

// Messages about stores that could not be read, each once.
function problems(a, b) {
    return list(a && a.problems).concat(list(b && b.problems)).map(function (p) { return str(p.message); })
        .filter(function (m, i, all) { return m && all.indexOf(m) === i; });
}
