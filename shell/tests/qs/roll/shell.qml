import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/roll"

// The roll plays from the old rect to the new, finishes under 600 ms, and leaves nothing behind.
ShellRoot {
    QsTest { id: t }
    RollContent { id: r; width: 1920; height: 1080 }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) {
                t.check("tst_roll_plays", r.play({ x: 0, y: 30, w: 960, h: 1050 }, { x: 960, y: 30, w: 960, h: 1050 }) && r.active)
                t.check("tst_roll_budget", Theme.motion.roll <= 600)
            } else if (step === 8) {
                t.check("tst_roll_done_and_gone", !r.active)
                t.check("tst_roll_missing_rect_refused", !r.play(null, { x: 0, y: 0, w: 1, h: 1 }))
                tick.running = false
                t.done()
            }
        }
    }
}
