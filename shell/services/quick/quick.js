.pragma library
// Quick settings (spec 5.4A): loadouts and the parsers behind the one-level-down toggles.

var DEFAULTS = {
    lecture:    { wifi: true, dnd: true,  audio: "", agents: "quiet" },
    forge:      { wifi: true, dnd: true,  audio: "", agents: "normal" },
    leisure:    { wifi: true, dnd: false, audio: "", agents: "quiet" },
    nightwatch: { wifi: true, dnd: true,  audio: "", agents: "held" }
};

function loadout(opts, name) {
    var d = DEFAULTS[name] || DEFAULTS.leisure, o = opts || {}, out = { name: name };
    ["wifi", "dnd", "audio", "agents"].forEach(function (k) {
        var v = o[name + "_" + k];
        out[k] = v === undefined ? d[k] : v;
    });
    return out;
}

// One line of `nmcli -t`: colons inside fields come escaped (\:).
function fields(line) {
    var f = [], cur = "";
    for (var i = 0; i < line.length; i++) {
        if (line[i] === "\\" && i + 1 < line.length) { cur += line[++i]; continue; }
        if (line[i] === ":") { f.push(cur); cur = ""; continue; }
        cur += line[i];
    }
    f.push(cur);
    return f;
}

// `nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list`. `login`: needs a user name as well (802.1X).
function wifi(text) {
    var by = {};
    String(text || "").split("\n").forEach(function (line) {
        if (!line) return;
        var f = fields(line), ssid = f[1], sig = Number(f[2]) || 0;
        if (!ssid || ssid === "--") return;
        var n = { ssid: ssid, signal: sig, secure: !!(f[3] && f[3] !== "--"), login: /802\.1X/.test(f[3] || ""), active: f[0] === "*" };
        var was = by[ssid];
        if (!was || n.active || (!was.active && sig > was.signal)) by[ssid] = was && was.active ? was : n;
    });
    return Object.keys(by).map(function (k) { return by[k]; })
        .sort(function (a, b) { return (b.active - a.active) || (b.signal - a.signal); });
}

// `nmcli -t -f NAME,TYPE connection show` -> names of saved Wi-Fi networks (normally the network's own name).
function saved(text) {
    return String(text || "").split("\n").map(fields).filter(function (f) { return f[1] === "802-11-wireless"; }).map(function (f) { return f[0]; });
}

// What nmcli said when connecting failed. `password`: it wants another password.
function wifiError(err, code) {
    if (code === 0) return "";
    var last = String(err || "").trim().split("\n").filter(function (l) { return /^Error/.test(l); }).pop() || "";
    if (/secrets|password|psk/i.test(last)) return { password: true, text: "That password didn't work." };
    return { password: false, text: last.replace(/^Error: (Connection activation failed: )?/, "") || "Could not connect." };
}

// `brightnessctl -m`: device,class,current,percent%,max
function brightness(text) {
    var m = /,(\d+)%,/.exec(String(text || ""));
    return m ? Number(m[1]) / 100 : null;
}
