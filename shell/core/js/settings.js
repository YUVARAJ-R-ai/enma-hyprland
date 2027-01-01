.pragma library
// Pure settings logic: manifest defaults < Nix defaults < user file. No Qt objects.

var SAFE_MODULES = ["bar", "menu"];
var OPTION_TYPES = ["bool", "int", "string", "enum", "list"];

function clone(v) { return v === undefined ? v : JSON.parse(JSON.stringify(v)); }
function isObj(v) { return v !== null && typeof v === "object" && !Array.isArray(v); }

function validateManifest(m) {
    var e = [];
    if (!isObj(m)) return ["manifest is not an object"];
    if (typeof m.id !== "string" || !m.id) e.push("id missing");
    if (m.kind !== "surface" && m.kind !== "service") e.push("kind must be surface|service");
    if (!isObj(m.variants) || Object.keys(m.variants).length === 0) e.push("variants missing");
    else if (!(m.default in m.variants)) e.push("default is not a variant");
    if (typeof m.preload !== "boolean") e.push("preload must be bool");
    var opts = m.options || {};
    if (!isObj(opts)) e.push("options must be an object");
    else Object.keys(opts).forEach(function (k) {
        var o = opts[k];
        if (!isObj(o) || OPTION_TYPES.indexOf(o.type) === -1) e.push("option " + k + ": bad type");
        else if (!("default" in o)) e.push("option " + k + ": missing default");
        else if (o.type === "enum" && !(Array.isArray(o.choices) && o.choices.length)) e.push("option " + k + ": enum needs choices");
    });
    return e;
}

function validValue(spec, v) {
    switch (spec.type) {
    case "bool": return typeof v === "boolean";
    case "int": return typeof v === "number" && Math.floor(v) === v;
    case "string": return typeof v === "string";
    case "enum": return spec.choices.indexOf(v) !== -1;
    case "list": return Array.isArray(v);
    }
    return false;
}

// Apply one layer ({safeMode?, modules?}) onto the resolved result; bad values are skipped and reported.
function applyLayer(out, byId, layer, where) {
    if (layer === null || layer === undefined) return;
    if (!isObj(layer)) { out.errors.push(where + ": not a JSON object, ignored"); return; }
    if ("safeMode" in layer) {
        if (typeof layer.safeMode === "boolean") out.safeMode = layer.safeMode;
        else out.errors.push(where + ": safeMode must be bool");
    }
    var mods = layer.modules;
    if (mods === undefined) return;
    if (!isObj(mods)) { out.errors.push(where + ": modules must be an object"); return; }
    Object.keys(mods).forEach(function (id) {
        var m = byId[id], u = mods[id], r = out.modules[id];
        if (!m) { out.errors.push(where + ": unknown module " + id); return; }
        if (!isObj(u)) { out.errors.push(where + ": " + id + " must be an object"); return; }
        if ("enabled" in u) {
            if (typeof u.enabled === "boolean") r.enabled = u.enabled;
            else out.errors.push(where + ": " + id + ".enabled must be bool");
        }
        if ("variant" in u) {
            if (typeof u.variant === "string" && u.variant in m.variants) r.variant = u.variant;
            else out.errors.push(where + ": " + id + ".variant " + JSON.stringify(u.variant) + " unknown");
        }
        var o = u.options;
        if (o === undefined) return;
        if (!isObj(o)) { out.errors.push(where + ": " + id + ".options must be an object"); return; }
        var specs = m.options || {};
        Object.keys(o).forEach(function (k) {
            if (!(k in specs)) out.errors.push(where + ": " + id + ".options." + k + " unknown");
            else if (!validValue(specs[k], o[k])) out.errors.push(where + ": " + id + ".options." + k + " wrong type");
            else r.options[k] = clone(o[k]);
        });
    });
}

function resolve(manifests, nixDefaults, user) {
    var out = { safeMode: false, modules: {}, errors: [] };
    var byId = {};
    (manifests || []).forEach(function (m) {
        byId[m.id] = m;
        var opts = {};
        Object.keys(m.options || {}).forEach(function (k) { opts[k] = clone(m.options[k].default); });
        out.modules[m.id] = { enabled: true, variant: m.default, options: opts };
    });
    applyLayer(out, byId, nixDefaults, "nix defaults");
    applyLayer(out, byId, user, "settings.json");
    if (out.safeMode)
        Object.keys(out.modules).forEach(function (id) {
            out.modules[id].enabled = SAFE_MODULES.indexOf(id) !== -1;
        });
    return out;
}

// key "enabled"/"variant" set the module field; any other key is an option.
function setOption(settings, id, key, value) {
    var next = isObj(settings) ? clone(settings) : {};
    if (!isObj(next.modules)) next.modules = {};
    if (!isObj(next.modules[id])) next.modules[id] = {};
    var m = next.modules[id];
    if (key === "enabled" || key === "variant") m[key] = clone(value);
    else {
        if (!isObj(m.options)) m.options = {};
        m.options[key] = clone(value);
    }
    return next;
}

// Back to the defaults for one module; `keep` names options that are not settings, such as which world is on.
function reset(settings, id, keep) {
    var next = clone(settings) || {}, m = next.modules && next.modules[id], kept = {};
    if (!isObj(m)) return next;
    (keep || []).forEach(function (k) { if (isObj(m.options) && k in m.options) kept[k] = m.options[k]; });
    if (Object.keys(kept).length) next.modules[id] = { options: kept }; else delete next.modules[id];
    return next;
}
function changed(settings, id, keep) {
    var m = isObj(settings) && isObj(settings.modules) && settings.modules[id];
    return isObj(m) && ("enabled" in m || "variant" in m || Object.keys(m.options || {}).some(function (k) { return (keep || []).indexOf(k) < 0; }));
}

function serialize(settings) {
    var body = { version: 1 };
    Object.keys(settings || {}).forEach(function (k) {
        if (k !== "version" && k !== "errors") body[k] = settings[k];
    });
    return JSON.stringify(body, null, 2) + "\n";
}
