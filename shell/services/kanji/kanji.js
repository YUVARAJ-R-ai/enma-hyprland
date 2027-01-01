.pragma library
// Workspace -> kanji: 学 study, 作 build, 話 comms, 遊 play, 鍛 training (spec 4.3).

var DEFAULT = ["学", "作", "話", "遊", "鍛"];

// Glyph for a workspace id; the number itself when there's no kanji for it.
function glyph(id, list) {
    var l = Array.isArray(list) ? list : DEFAULT;
    var i = Number(id);
    if (Math.floor(i) === i && i >= 1 && i <= l.length && typeof l[i - 1] === "string" && l[i - 1]) return l[i - 1];
    return String(id);
}

// Banner slots: 1..count always shown, plus any other existing normal workspace (id > 0).
function slots(count, existing) {
    var seen = {}, out = [];
    for (var i = 1; i <= count; i++) seen[i] = true;
    (existing || []).forEach(function (id) { if (id > 0) seen[id] = true; });
    Object.keys(seen).forEach(function (k) { out.push(Number(k)); });
    return out.sort(function (a, b) { return a - b; });
}
