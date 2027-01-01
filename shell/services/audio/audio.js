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

// ---- earphones in, earphones out ----
function external(name) { return /^(bluez_output\.|alsa_output\.usb-)/.test(name); }
// The output that was just plugged in or connected, or "". `before` null: the desktop has only just started.
function plugged(before, now) {
    var fresh = before ? now.filter(function (n) { return external(n) && before.indexOf(n) < 0; }) : [];
    return fresh[fresh.length - 1] || "";
}
// The sound card with an earphone jack (from `pw-dump`), or null. `ears`: the sound goes to the jack now.
function jack(text) {
    var all;
    try { all = JSON.parse(text); } catch (e) { return null; }
    if (!Array.isArray(all)) return null;
    function type(r) { var i = r.info || []; return String(i[i.indexOf("port.type") + 1] || ""); }
    for (var k = 0; k < all.length; k++) {
        var info = all[k].info || {}, p = info.props || {}, q = info.params || {}, name = String(p["device.name"] || "");
        var outs = (q.EnumRoute || []).filter(function (r) { return r.direction === "Output"; });
        var ear = outs.find(function (r) { return type(r) === "headphones"; });
        if (!ear || !/^alsa_card\.[\w.:-]+$/.test(name)) continue;
        var on = (q.Route || []).find(function (r) { return r.direction === "Output"; }) || {};
        return { device: all[k].id, card: name, sink: name.replace("alsa_card.", "alsa_output.") + ".", plugged: ear.available === "yes", ears: on.index === ear.index, route: on.index,
            ports: outs.filter(function (r) { return r.available !== "no"; }).map(function (r) { return { index: r.index, label: r.description }; }) };
    }
    return null;
}
// One word for where the sound goes.
function kind(name, ears) {
    return /^bluez_output\./.test(name) ? "Bluetooth" : /^alsa_output\.usb-/.test(name) || ears ? "Earphones" : /hdmi/.test(name) ? "Screen" : /^alsa_output\./.test(name) ? "Speakers" : "Sound";
}
