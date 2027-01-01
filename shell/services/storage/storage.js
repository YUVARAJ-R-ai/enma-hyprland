.pragma library
// Storehouse numbers (spec 5.10): df, warning levels, human sizes, processes grouped by app.

function df(text) {
    return String(text || "").split("\n").slice(1).map(function (l) { return l.trim().split(/\s+/); })
        .filter(function (f) { return f.length >= 4 && /^\d+$/.test(f[1]); })
        .map(function (f) { var size = Number(f[1]), used = Number(f[2]); return { mount: f[0], size: size, used: used, avail: Number(f[3]), pct: size ? used / size : 0 }; });
}

function level(pct, warn, crit) { return pct >= (crit || 0.95) ? "crit" : pct >= (warn || 0.85) ? "warn" : "ok"; }

// One warning per level, remembered across restarts: "warn" once, "crit" once, and again only after there was room.
// -> { tell, told } where told is what to remember.
function warning(told, pct, warn, crit) {
    var rank = { ok: 0, warn: 1, crit: 2 }, now = level(pct, warn, crit);
    if (rank[now] > (rank[told] || 0)) return { tell: true, told: now };
    return { tell: false, told: pct < (warn || 0.85) - 0.03 ? "ok" : told || "ok" };
}

function parent(path) { var i = path.lastIndexOf("/"); return i <= 0 ? "/" : path.slice(0, i); }
function depth(path) { return path === "/" ? 0 : path.split("/").length - 1; }
function under(path, folder) { return folder === "/" || path === folder || path.indexOf(folder + "/") === 0; }

// What is in `folder`, from the measurements (each reaches three levels down). null: not measured yet.
function look(trees, folder) {
    var best = null;
    Object.keys(trees || {}).forEach(function (k) {
        var t = trees[k];
        if (t.at && under(folder, k) && depth(folder) - depth(k) < 3 && (!best || t.at > best.at)) best = t;
    });
    if (!best) return null;
    var own = best.rows.find(function (r) { return r[0] === folder; });
    var total = folder === best.folder ? best.total : own ? own[1] : 0;
    var rows = best.rows.filter(function (r) { return parent(r[0]) === folder && r[0] !== folder; })
        .map(function (r) { return { path: r[0], name: r[0].slice(r[0].lastIndexOf("/") + 1), bytes: r[1], dir: r[2] }; });
    var sum = rows.reduce(function (a, r) { return a + r.bytes; }, 0);
    return { folder: folder, at: best.at, total: total, rows: rows, rest: Math.max(0, total - sum) };
}

// The scan has stopped. One that never got to its end says so, instead of looking complete.
function ended(b) {
    if (b && b.done) return b;
    return { done: true, scannedAt: b ? b.scannedAt : 0, categories: ((b && b.categories) || []).concat([{ id: "stopped", label: "The rest", bytes: 0, items: [], error: "The check stopped halfway. Press Look again." }]) };
}

// The breakdown without what `action` just cleared, until the next scan.
function cleared(b, action) {
    if (!b || !b.categories) return b;
    return Object.assign({}, b, { categories: b.categories.map(function (c) {
        var all = !!c.all && c.all.action === action;
        var left = c.items.filter(function (i) { return !(i.action === action || (all && !i.note)); });
        if (left.length === c.items.length) return c;
        var gone = c.items.reduce(function (a, i) { return a + (left.indexOf(i) < 0 && !i.note ? i.bytes : 0); }, 0);
        return Object.assign({}, c, { items: left, bytes: Math.max(0, c.bytes - gone),
            all: c.all && !all && c.all.bytes > gone ? Object.assign({}, c.all, { bytes: c.all.bytes - gone }) : null });
    }) });
}

// What well-known folders are, in plain words.
var HINTS = { ".cache": "Caches, see Free up space", "nix": "Programs and older system versions", "node_modules": "Downloaded code of a project", ".venv": "Python environment of a project",
    ".gradle": "Android build files", ".arduino15": "Arduino boards and tools", "$RECYCLE.BIN": "Windows recycle bin", "WpSystem": "Data of Windows Store apps", "WindowsApps": "Windows Store apps",
    ".Trash-1000": "Trash", ".config": "Settings and data of your apps", ".local": "Data of your apps", "var": "Logs, databases and Docker", "Trash": "Trash" };
function hint(name) { return HINTS[name] || ""; }

function ago(t, now) {
    var m = Math.round((now - t) / 60000);
    return m < 2 ? "just now" : m < 90 ? m + " minutes ago" : m < 2160 ? Math.round(m / 60) + " hours ago" : Math.round(m / 1440) + " days ago";
}

function human(bytes) {
    var u = ["B", "KB", "MB", "GB", "TB"], v = Number(bytes) || 0, i = 0;
    while (v >= 1024 && i < u.length - 1) { v /= 1024; i++; }
    return i === 0 ? v + " B" : v.toFixed(1) + " " + u[i];
}

// The windows of one app from procs(). By process: a window's name often isn't its program's (chrome, google-chrome).
function windows(proc, tops) { return tops.filter(function (t) { return proc.pids.indexOf(t.pid) >= 0; }).map(function (t) { return t.address; }); }

// Processes grouped by app: climb to the ancestor just below a launcher. Anything under Orca is "Orca".
var LAUNCHERS = ["systemd", "init", "Hyprland", ".Hyprland-wrapp", "sh", "bash", "dash", "uwsm"];
function procs(psText) {
    var p = {};
    String(psText || "").split("\n").forEach(function (l) {
        var m = /^\s*(\d+)\s+(\d+)\s+(\d+)\s+(.+?)\s*$/.exec(l);
        if (m) p[m[1]] = { pid: m[1], ppid: m[2], rss: Number(m[3]), comm: m[4] };
    });
    var groups = {};
    Object.keys(p).forEach(function (pid) {
        var cur = p[pid], orca = /orca/i.test(cur.comm), guard = 0;
        while (p[cur.ppid] && LAUNCHERS.indexOf(p[cur.ppid].comm) === -1 && guard++ < 64) {
            cur = p[cur.ppid]; if (/orca/i.test(cur.comm)) orca = true;
        }
        var app = orca ? "Orca" : cur.comm;
        if (!groups[app]) groups[app] = { app: app, rss: 0, count: 0, pids: [] };
        groups[app].rss += p[pid].rss; groups[app].count++; groups[app].pids.push(Number(pid));
    });
    return Object.keys(groups).map(function (k) { return groups[k]; }).sort(function (a, b) { return b.rss - a.rss; });
}
