.pragma library
// Names a person would use, and the microphones and speakers a sound card keeps switched off (from `pw-dump`).

function name(n) {
    var t = n.description || n.nickname || n.name || "Sound";
    return t.replace(/ (Analog|Digital) (Stereo|Mono|Surround [\d.]+)( \(.*\))?$/, "").replace(/ (Mono|Stereo)$/, "").replace(/ Controller$/, "").trim();
}
// -> [{ device, profile, input, label, card }]: things that are there but off, and the card profile that turns them on.
function asleep(text) {
    var all, out = [];
    try { all = JSON.parse(text); } catch (e) { return out; }
    if (!Array.isArray(all)) return out;
    all.forEach(function (o) {
        var info = o.info || {}, p = info.props || {}, q = info.params || {};
        if (p["media.class"] !== "Audio/Device" || !Array.isArray(q.EnumProfile)) return;
        var active = ((q.Profile || [])[0] || {}).name || "off";
        ["input:", "output:"].forEach(function (want) {
            if (active === "pro-audio" || active.indexOf(want) >= 0) return;
            var port = (q.EnumRoute || []).find(function (r) { return r.direction === (want === "input:" ? "Input" : "Output") && r.available !== "no"; });
            if (!port) return;
            // Keep what is on now: only a profile that adds to it.
            var add = q.EnumProfile.find(function (e) { return e.available !== "no" && e.name.indexOf(want) >= 0 && (active === "off" || e.name.split("+").indexOf(active) >= 0); });
            if (add && Number.isInteger(o.id) && Number.isInteger(add.index)) out.push({ device: o.id, profile: add.index, input: want === "input:", label: port.description || (want === "input:" ? "Microphone" : "Speakers"), card: name({ description: p["device.description"] }) });
        });
    });
    return out;
}
