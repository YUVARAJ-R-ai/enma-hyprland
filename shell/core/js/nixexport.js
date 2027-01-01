.pragma library
// "Pin to Nix": render settings as a home-manager snippet.

function str(s) {
    return '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\$\{/g, "\\${") + '"';
}

function key(k) { return /^[A-Za-z_][A-Za-z0-9_']*$/.test(k) ? k : str(k); }

function value(v) {
    if (Array.isArray(v)) return "[ " + v.map(value).join(" ") + " ]";
    if (typeof v === "string") return str(v);
    if (typeof v === "boolean" || typeof v === "number") return String(v);
    if (v === null || v === undefined) return "null";
    return "{ " + Object.keys(v).sort().map(function (k) { return key(k) + " = " + value(v[k]) + ";"; }).join(" ") + " }";
}

function toNix(settings) {
    var lines = ["programs.osRise.settings = {"];
    if (settings && "safeMode" in settings) lines.push("  safeMode = " + value(settings.safeMode) + ";");
    var mods = (settings && settings.modules) || {};
    Object.keys(mods).sort().forEach(function (id) {
        var m = mods[id], p = "  modules." + key(id) + ".";
        if ("enabled" in m) lines.push(p + "enabled = " + value(m.enabled) + ";");
        if ("variant" in m) lines.push(p + "variant = " + value(m.variant) + ";");
        var o = m.options || {};
        Object.keys(o).sort().forEach(function (k) { lines.push(p + "options." + key(k) + " = " + value(o[k]) + ";"); });
    });
    lines.push("};");
    return lines.join("\n") + "\n";
}
