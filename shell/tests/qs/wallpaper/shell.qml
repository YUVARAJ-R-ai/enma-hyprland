import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/wallpaper"

ShellRoot {
    id: r
    property int commits: 0
    QsTest { id: t }
    WallContent { id: w; width: 1280; height: 800 }
    WallContent { id: w2; width: 640; height: 400 }   // a second screen
    Connections { target: Worlds; function onCommitted() { r.commits++ } }
    Timer {
        interval: 600; running: true
        onTriggered: {
            t.check("tst_wall_offsets", w.offsetFor(3) === 0 && w.offsetFor(1) === -0.024 && w.offsetFor(5) === 0.024 && w.offsetFor(-98) === 0)
            t.check("tst_wall_default_scene", w.image.endsWith("/worlds/ink/shinobi.jpg") && w.painted && w.now.image === w.image && w.now.ready && !w.kind, w.now.image)
            const all = ["assemble", "cuts", "burn", "drawn", "web", "wave", "wash"]
            t.check("tst_wall_scene_times", all.every(k => w.length[k] > w.late[k] && w.late[k] > 0))
            // Rapid choices: the last one wins, on both screens, and nothing is left loaded or running.
            Worlds.nextPicture()
            hurry.start()
        }
    }
    Timer { id: hurry; interval: 150; onTriggered: { Worlds.nextPicture(); done.start() } }
    Timer {
        id: done; interval: 4500
        onTriggered: {
            const ok = x => x.now.image.endsWith("/realm.jpg") && String(x.now.dep.source).endsWith("/realm-d.jpg") && !x.kind && x.next.image === "" && x.now.ready
            t.check("tst_wall_last_choice_wins", ok(w) && ok(w2) && !Worlds.switching && r.commits >= 1, w.now.image + "|" + w.kind + "|" + w.next.image + "|" + r.commits)
            t.check("tst_wall_theme_follows", w.image.endsWith("/realm.jpg") && Theme.glass.endsWith("/realm-glass.jpg"), w.image + " " + Theme.glass)
            Settings.save({ modules: { wallpaper: { options: { image: Registry.root + "/worlds/ink/realm-glass.jpg" } } } })
            own.start()
        }
    }
    Timer {
        id: own; interval: 500
        onTriggered: {
            t.check("tst_wall_own_image", !w.painted && w.now.image.endsWith("/realm-glass.jpg"), w.now.image)
            Worlds.choose("ink", 1)
            last.start()
        }
    }
    Timer {
        id: last; interval: 50
        onTriggered: {
            t.check("tst_wall_own_image_commits_at_once", !Worlds.switching && w.now.image.endsWith("/realm-glass.jpg"))
            t.check("tst_wall_no_video_process", w.video === "")
            t.done()
        }
    }
}
