import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./modules/world"

ShellRoot {
    id: root
    property int commits: 0
    property var applied: []
    property int asked: 0
    QsTest { id: t }
    Main { id: world; onApplied: id => root.applied.push(id) }
    FileView { id: mark; path: Settings.dir + "/current/mark"; blockLoading: true; printErrors: false }
    Connections { target: Bus; function onRequest(target) { if (target === "kitty") root.asked++ } }
    Connections { target: Worlds; function onCommitted() { root.commits++ } }
    Timer {
        interval: 400; running: true
        onTriggered: {
            t.check("tst_world_starts_ink", Worlds.started && Worlds.shown === "ink" && root.commits === 0, Worlds.shown)
            t.check("tst_world_skips_broken", JSON.stringify(Worlds.ids) === '["ink","night"]', JSON.stringify(Worlds.ids))
            t.check("tst_world_unknown_refused", !Worlds.choose("nope", 0) && Worlds.target === "ink")
            Worlds.next()
            t.check("tst_world_waits_for_picture", Worlds.switching && Worlds.target === "night" && Theme.you.toString() === "#c8321f", Theme.you)
            Worlds.commit()
            t.check("tst_world_changes_together", !Worlds.switching && Theme.you.toString() === "#ff5a6e" && Theme.radius === 20 && Theme.glass.endsWith("/night/spider-glass.jpg"), Theme.you + Theme.glass)
            Worlds.next(); Worlds.next(); Worlds.next()
            Worlds.commit()
            t.check("tst_world_rapid_keeps_last", Worlds.shown === "ink" && root.commits === 2, Worlds.shown + root.commits)
            Worlds.nextPicture()
            t.check("tst_world_next_picture", Worlds.target === "ink" && Worlds.targetPicture === 1)
            Worlds.commit()
            t.check("tst_world_dark_first", Worlds.mode === "dark" && Theme.ink.hslLightness < .3)
            Worlds.flip()
            t.check("tst_world_mode_waits_too", Worlds.switching && Theme.ink.hslLightness < .3)
            Worlds.commit()
            t.check("tst_world_light", Worlds.mode === "light" && Theme.ink.hslLightness > .6 && Theme.wallpaper === "" && Worlds.url("image").indexOf("-light") > 0, Worlds.url("image"))
            Worlds.setMode("dark")
            Worlds.commit()
            Settings.setSafe(true)
            Worlds.commit()
            t.check("tst_world_safe_mode_is_ink", Worlds.shown === "ink" && Worlds.picture === 0)
            Settings.setSafe(false)
            Worlds.choose("night", 0)
            Worlds.commit()
            apps.start()
        }
    }
    Timer {
        id: apps; interval: 3000
        onTriggered: {
            mark.reload()
            t.check("tst_world_apps_follow_the_last", root.applied[root.applied.length - 1] === "night" && root.applied.length <= 2, JSON.stringify(root.applied))
            t.check("tst_world_files_written", mark.text().trim() === "✺", mark.text())
            t.check("tst_world_terminals_told", root.asked === root.applied.length, root.asked)
            t.done()
        }
    }
}
