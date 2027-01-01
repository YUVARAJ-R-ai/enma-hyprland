.pragma library
// Phone link (spec 8): KDE Connect device list and the lock-when-away rule.

function devices(text) {
    return String(text || "").split("\n").map(function (l) { return l.trim(); }).filter(function (l) { return l; })
        .map(function (l) { var i = l.indexOf(" "); return i < 0 ? { id: l, name: l } : { id: l.substring(0, i), name: l.substring(i + 1) }; });
}

// Away = it was seen before, and not for `graceMs`. Never seen -> not away (nothing to lock on).
function away(lastSeenMs, nowMs, graceMs) { return lastSeenMs > 0 && nowMs - lastSeenMs > (graceMs || 30000); }
