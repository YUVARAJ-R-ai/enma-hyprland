.pragma library
// The owner's saved looks: whole combinations saved and loaded in one press (worlds replaced the built-in ones). A preset only
// names what it changes; everything else the owner chose stays.

function clone(v) { return v === undefined ? v : JSON.parse(JSON.stringify(v)); }
function isObj(v) { return v !== null && typeof v === "object" && !Array.isArray(v); }

function apply(user, preset) {
    var out = isObj(user) ? clone(user) : {};
    out.modules = isObj(out.modules) ? out.modules : {};
    var mods = (preset && preset.modules) || {};
    Object.keys(mods).forEach(function (id) {
        var cur = isObj(out.modules[id]) ? out.modules[id] : {}, p = mods[id];
        if ("enabled" in p) cur.enabled = p.enabled;
        if ("variant" in p) cur.variant = p.variant;
        if (isObj(p.options)) {
            cur.options = isObj(cur.options) ? cur.options : {};
            Object.keys(p.options).forEach(function (k) { cur.options[k] = clone(p.options[k]); });
        }
        out.modules[id] = cur;
    });
    return out;
}

function capture(user, name) {
    var n = String(name || "").trim(), out = isObj(user) ? clone(user) : {};
    if (!n) return out;
    out.presets = isObj(out.presets) ? out.presets : {};
    out.presets[n] = { modules: clone(isObj(out.modules) ? out.modules : {}) };
    delete out.presets[n].modules.menu;   // the menu itself is never part of a look
    return out;
}

function names(builtin, user) {
    var custom = user && isObj(user.presets) ? Object.keys(user.presets) : [];
    return Object.keys(builtin || {}).concat(custom.filter(function (n) { return !(n in (builtin || {})); }));
}

function find(builtin, user, name) {
    if (user && isObj(user.presets) && user.presets[name]) return user.presets[name];
    return (builtin && builtin[name]) || null;
}
