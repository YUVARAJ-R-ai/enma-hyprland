import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/warm"

// Without a Hyprland session nothing is started, whatever the memory; the module only says what it would run.
ShellRoot {
    id: root
    property var seen: []
    QsTest { id: t }
    Main { id: w; onRan: cmd => root.seen.push(cmd[0]) }
    Timer {
        interval: 200; running: true
        onTriggered: {
            t.check("tst_warm_waits_after_login", root.seen.length === 0)
            w.start()
            t.check("tst_warm_dry_run", w.dryRun && root.seen.every(c => c === "thunar"), JSON.stringify(root.seen))
            t.done()
        }
    }
}
