import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import "curves.js" as C

// Window look and motion of the world that is on (design section 5), applied to the Hyprland instance
// this shell runs in. "world" follows the world's own curves; Snap / Glide / Weight are the owner's pick.
// Variants share this file, so switching re-applies without reloading.
Scope {
    id: motion

    readonly property string moduleId: "motion"
    readonly property string variant: (Settings.module(moduleId) || { variant: "world" }).variant
    readonly property string curves: variant === "world" ? (Worlds.world.motion || "snap") : variant
    signal ran(string batch)

    function apply() {
        if (!Worlds.started) return
        const t = Registry.readJson(Registry.root + "/modules/motion/curves.json")
        const l = Registry.readJson(Registry.root + "/modules/motion/look.json")
        if (!t.ok || !l.ok) return Log.error(moduleId, t.error || l.error)
        const batch = C.batch(t.value, curves, C.look(l.value, Theme.palette, Worlds.world.radius ?? 12).concat(C.wishes(opts)), opts.speed)
        ran(batch)
        if (!Paths.inHyprland) return Log.warn(moduleId, "no Hyprland instance; look not applied")
        Quickshell.execDetached(["hyprctl", "--batch", batch])
        Log.info(moduleId, "applied " + curves + " for " + Worlds.shown)
    }

    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property string wish: JSON.stringify(opts)   // changes only when a value does
    onWishChanged: later.restart()
    Timer { id: later; interval: 200; onTriggered: motion.apply() }   // a button held down: once at the end
    onVariantChanged: apply()
    Component.onCompleted: apply()
    Connections { target: Worlds; function onCommitted() { motion.apply() } function onStartedChanged() { motion.apply() } }
    // A rebuild makes Hyprland re-read its config, which puts the login look back: apply ours again.
    Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "configreloaded") motion.apply() } }
}
