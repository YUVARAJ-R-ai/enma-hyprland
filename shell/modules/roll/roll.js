.pragma library
// 3D roll on window move (spec 6.3, approach 1: the snapshot trick).

var STYLES = {
    swing:    { axis: { x: 0, y: 1, z: 0 }, angles: [0, -22, 0] },
    cardflip: { axis: { x: 0, y: 1, z: 0 }, angles: [0, 90, 0] },
    tumble:   { axis: { x: 1, y: 0, z: 0 }, angles: [0, 180, 360] },
    barrel:   { axis: { x: 0, y: 0, z: 1 }, angles: [0, 180, 360] }
};
function keyframes(style) { return style === "off" ? null : (STYLES[style] || STYLES.swing); }

// `hyprctl activewindow -j` -> { x, y, w, h }
function rect(text) {
    try {
        var j = JSON.parse(text);
        if (!j.at || !j.size || j.at.length < 2 || j.size.length < 2) return null;
        return { x: j.at[0], y: j.at[1], w: j.size[0], h: j.size[1] };
    } catch (e) { return null; }
}

// `hyprctl animations -j` -> the windowsMove line as a keyword value, so it is restored exactly.
function windowsMove(text) {
    try {
        var j = JSON.parse(text), list = Array.isArray(j[0]) ? j[0] : j;
        var a = list.filter(function (x) { return x && x.name === "windowsMove"; })[0];
        if (!a) return "";
        return ["windowsMove", a.enabled ? 1 : 0, a.speed, a.bezier].concat(a.style ? [a.style] : []).join(",");
    } catch (e) { return ""; }
}

// Move with Hyprland's own animation off, then put it back; the overlay does the motion.
function moveBatch(dir, restore) {
    if (["l", "r", "u", "d"].indexOf(dir) === -1 || !restore) return "";
    return "keyword animation windowsMove,0 ; dispatch movewindow " + dir + " ; keyword animation " + restore;
}
