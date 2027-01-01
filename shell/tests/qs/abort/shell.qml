import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/orca"
import "./modules/abort"

// First press interrupts the working agents (and SIGINTs registered PIDs); a second press within
// 2 s closes them (SIGKILL). Commands are captured, never run. The flash is one-shot.
ShellRoot {
    QsTest { id: t }
    property var cmds: []
    AbortContent { id: a; width: 800; height: 600; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")) }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 5) {
                t.check("tst_abort_crew_loaded", Orca.crew.length === 2, JSON.stringify(Orca.crew))
                t.check("tst_abort_first_press_interrupts", a.press() === "interrupt")
                t.check("tst_abort_interrupt_cmds", cmds.filter(c => c.indexOf("terminal send") !== -1 && c.indexOf("--interrupt") !== -1).length === 2 && cmds.some(c => c.indexOf(" INT") !== -1), cmds.join(" | "))
                t.check("tst_abort_flash", a.flashing)
                cmds = []
                Bus.send("abort", "press")
                t.check("tst_abort_second_press_kills", cmds.filter(c => c.indexOf("terminal close") !== -1).length === 2 && cmds.some(c => c.indexOf(" KILL") !== -1), cmds.join(" | "))
            } else if (step === 25) {
                t.check("tst_abort_flash_one_shot", !a.flashing)
                tick.running = false
                t.done()
            }
        }
    }
}
