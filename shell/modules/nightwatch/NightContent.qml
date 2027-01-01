pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.core
import qs.services.night
import qs.services.notifs
import "../../services/voice/voice.js" as V

// Night watch (spec 5.9): after bedtime the screen gets warmer and dimmer (a Hyprland screen
// shader, written with the chosen strength), frost gathers at the edges, and one dry comment.
// Everything is drawn once; nothing animates while it's on.
Item {
    id: root

    readonly property string moduleId: "nightwatch"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property string tone: ((Settings.module("personality") || { options: {} }).options.voice) || "sarcastic"
    readonly property bool on: Night.on
    readonly property string shaderPath: Paths.runtime + "/nightwatch.frag"
    property bool dryRun: false
    property bool commented: false
    signal ran(var cmd)

    function run(cmd) { ran(cmd); if (!dryRun) Quickshell.execDetached(cmd) }

    // GLSL for Hyprland's decoration:screen_shader. Warmth pulls blue down and red up; dim scales.
    function shaderSource() {
        const w = Math.max(0, Math.min(100, opts.warmth === undefined ? 35 : opts.warmth)) / 100
        const d = 1 - Math.max(0, Math.min(100, opts.dim === undefined ? 15 : opts.dim)) / 100 * 0.6
        return "#version 300 es\nprecision mediump float;\nin vec2 v_texcoord;\nuniform sampler2D tex;\nout vec4 fragColor;\n"
             + "void main() {\n    vec4 c = texture(tex, v_texcoord);\n"
             + "    c.rgb *= vec3(1.0, " + (1 - w * 0.25).toFixed(3) + ", " + (1 - w * 0.6).toFixed(3) + ") * " + d.toFixed(3) + ";\n"
             + "    fragColor = c;\n}\n"
    }
    function apply() {
        if (!Paths.inHyprland && !dryRun) return
        if (on) {
            // The runtime folder may not exist yet: write the shader, then point Hyprland at it.
            run(["sh", "-c", 'mkdir -p "${1%/*}" && printf "%s" "$2" > "$1" && hyprctl keyword decoration:screen_shader "$1"', "sh", shaderPath, shaderSource()])
            if (opts.comment !== false && !commented) {
                commented = true
                Notifs.ingest({ appName: "Night watch", summary: V.line("nightwatch", tone, {}) || "It's past bedtime.", body: "", urgency: 1 })
            }
        } else {
            commented = false
            run(["hyprctl", "keyword", "decoration:screen_shader", "[[EMPTY]]"])
        }
    }
    onOnChanged: apply()
    Component.onCompleted: if (on) apply()

    // Frost: ferns creeping in from the edges, thickest in the corners (tools/art/inkwash.py).
    Image {
        anchors.fill: parent
        visible: root.on && root.opts.frost !== false
        source: visible ? "file://" + Quickshell.shellDir + "/assets/scenes/frost.png" : ""
        opacity: 0.26
        smooth: true
        asynchronous: true
    }
}
