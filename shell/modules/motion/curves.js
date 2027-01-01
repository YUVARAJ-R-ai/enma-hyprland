.pragma library
// Window-motion curves -> hyprctl keyword commands. The table is curves.json (shared with Nix).

function commands(table, variant) {
    if (!table || typeof table !== "object") return [];
    var v = table[variant] || table.snap;
    if (!v) return [];
    return (v.bezier || []).map(function (b) { return "bezier " + b; })
        .concat((v.animation || []).map(function (a) { return "animation " + a; }));
}

// One `hyprctl --batch` string, so a switch is a single process.
function batch(table, variant, looks, speed) {
    return paced(commands(table, variant), speed).concat(looks || []).map(function (c) { return "keyword " + c; }).join(" ; ");
}

// The owner's own wishes for windows (Settings, Windows). Only numbers and fixed words get out of here.
var CORNERS = { square: 0, soft: 10, round: 20 };
var SPEED = { calm: 1.5, quick: .6 };
function wishes(o) {
    function num(v, d, max) { v = Number(v); return isFinite(v) ? Math.max(0, Math.min(max, Math.round(v))) : d; }
    var out = ["general:gaps_out " + num(o.gaps, 10, 60), "general:gaps_in " + num(o.between, 5, 30), "general:border_size " + num(o.border, 2, 8),
               "decoration:shadow:enabled " + (o.shadow !== false), "decoration:blur:enabled " + (o.blur !== false),
               "decoration:dim_inactive " + (num(o.dim, 0, 60) > 0), "decoration:dim_strength " + num(o.dim, 0, 60) / 100,
               "animations:enabled " + (o.speed !== "off")];
    if (o.corners in CORNERS) out.push("decoration:rounding " + CORNERS[o.corners]);
    return out;
}
// "windows, 1, 4, snap" -> the same with another duration (third field, tenths of a second)
function paced(cmds, speed) {
    var k = SPEED[speed];
    return !k ? cmds : cmds.map(function (c) {
        var m = /^(animation [^,]+,\s*1,\s*)([\d.]+)(.*)$/.exec(c);
        return m ? m[1] + Math.max(.5, Math.round(m[2] * k * 10) / 10) + m[3] : c;
    });
}

function hex(c, fallback) {   // worlds are installed files: nothing but a colour may reach hyprctl
    return /^#[0-9a-fA-F]{6}$/.test(c) ? c.slice(1).toLowerCase() : fallback;
}

// Window look (rounding, frame, shadow, gaps): look.json plus what the world brings. nix/hyprland/look.nix
// builds the same values for login: change both together.
function look(base, colors, radius) {
    var out = [];
    (function walk(o, path) {
        for (var k in o) {
            if (o[k] !== null && typeof o[k] === "object") walk(o[k], path + k + ":");
            else out.push(path + k + " " + o[k]);
        }
    })(base || {}, "");
    var frame = hex(colors.winAccent, "e0a030");
    return out.concat([
        "decoration:rounding " + Math.max(0, Math.min(30, Math.round(Number(radius)) || 0)),
        "general:col.active_border rgb(" + frame + ") rgb(" + hex(colors.accent, frame) + ") 45deg",
        "general:col.inactive_border rgba(" + frame + "40)"
    ]);
}
