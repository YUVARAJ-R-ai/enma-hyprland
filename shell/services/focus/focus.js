.pragma library
// Focus tracking (spec 5.9) from the window in front only. Never reads keystrokes (R8).

var DEFAULT_RULES = {
    work: ["kitty", "code", "codium", "orca", "jetbrains", "obsidian", "zathura", "libreoffice", "blender", "kicad"],
    drift: ["YouTube", "Instagram", "Reels", "Shorts", "TikTok", "Netflix", "Twitch", "Reddit", "Prime Video", "Hotstar"]
};

function lower(s) { return String(s || "").toLowerCase(); }
function driftLabel(win, rules) {
    var hay = lower(win.cls) + " " + lower(win.title);
    var hit = ((rules || DEFAULT_RULES).drift || []).filter(function (p) { return p && hay.indexOf(lower(p)) !== -1; })[0];
    return hit || "";
}
function classify(win, rules) {
    var r = rules || DEFAULT_RULES;
    if (driftLabel(win, r)) return "drift";
    var cls = lower(win.cls);
    return cls && (r.work || []).some(function (w) { return w && cls.indexOf(lower(w)) !== -1; }) ? "focus" : "neutral";
}
