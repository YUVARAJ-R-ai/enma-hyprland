import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/kitty"

ShellRoot {
    QsTest { id: t }
    property var cmds: []
    Main { id: k; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")) }
    Timer {
        interval: 300; running: true
        onTriggered: {
            t.check("tst_kitty_waits_for_a_world", cmds.length === 0)
            Bus.send("kitty", "sync")
            t.check("tst_kitty_asks_the_engine", cmds.length === 1 && cmds[0].endsWith("/services/themes/os_rise_theme.py kitty /tmp/kitty"), cmds[0])
            Settings.setSafe(true)
            Bus.send("kitty", "sync")
            t.check("tst_kitty_safe_mode_is_quiet", cmds.length === 1)
            t.done()
        }
    }
}
