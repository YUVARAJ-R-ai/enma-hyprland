import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/storage"
import "./services/sys"
import "./modules/storehouse"

// Cleanups always preview first (a dry run shows what they free) and act on the second press;
// Nix GC goes to a terminal. Gauges and grouped processes load. Commands are captured.
ShellRoot {
    QsTest { id: t }
    property var cmds: []
    StoreContent { id: s; width: 480; height: 600; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")) }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 2) {
                s.opened()
                t.check("tst_store_first_press_previews", s.ask("nix-gc:5") === "confirm" && s.pending === "nix-gc:5")
            } else if (step === 10) {
                t.check("tst_store_preview_terminal", s.preview !== null && s.preview.terminal.indexOf("+5") !== -1, JSON.stringify(Storage.lastClean))
                t.check("tst_store_second_press_terminal", s.ask("nix-gc:5") === "done" && cmds.some(c => c.indexOf("kitty") === 0 && c.indexOf("nix-collect-garbage") !== -1), cmds.join(" | "))
                t.check("tst_store_drives", Array.isArray(Storage.drives) && s.tabs.length === 3 && s.tab === "Drives")
                t.check("tst_store_disks", Storage.disks.length >= 1)
                t.check("tst_store_procs_grouped", Storage.procs.length >= 1 && Sys.watchers === 1, Storage.procs.length)
                s.closed()
                t.check("tst_store_stops_reading", Sys.watchers === 0)
                tick.running = false
                t.done()
            }
        }
    }
}
