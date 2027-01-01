import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/osd"

// Brush Stroke paints to the level (scale only), holds, then fades out and goes idle.
ShellRoot {
    QsTest { id: t }
    OsdContent { id: o }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) {
                t.check("tst_osd_idle", !o.active && o.opacity === 0)
                o.show("volume", 0.4, false)
                t.check("tst_osd_shows", o.active && o.opacity === 1)
            } else if (step === 8) {
                t.check("tst_osd_painted_to_level", Math.abs(o.painted - 0.4) < 0.001, o.painted)
                o.show("brightness", 0.8, false)
            } else if (step === 15) {
                t.check("tst_osd_repaints", Math.abs(o.painted - 0.8) < 0.001 && o.kind === "brightness", o.painted)
            } else if (step === 25) {
                t.check("tst_osd_fades_idle", !o.active && o.opacity === 0, o.opacity)
                tick.running = false
                t.done()
            }
        }
    }
}
