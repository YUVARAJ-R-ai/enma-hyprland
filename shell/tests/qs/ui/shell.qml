import QtQuick
import Quickshell
import "./core"
import "./lib"

// Shared look pieces: entrances finish shown and hide again, the spark is one-shot, gauge colours.
ShellRoot {
    QsTest { id: t }
    Item {
        width: 400; height: 300
        Entrance { id: slash; width: 200; height: 100; style: "slash"; Rectangle { anchors.fill: parent; color: Theme.panel } }
        Entrance { id: mat; width: 200; height: 100; style: "materialize" }
        Entrance { id: unf; width: 200; height: 100; style: "unfurl" }
        Spark { id: spark; anchors.fill: parent }
        Gauge { id: gauge; width: 60; height: 60 }
    }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) {
                t.check("tst_ui_hidden_at_start", slash.reveal === 0 && !slash.animating)
                slash.shown = true; mat.shown = true; unf.shown = true
                spark.play(100, 100)
                t.check("tst_ui_entrance_animating", slash.animating && mat.animating && unf.animating)
                t.check("tst_ui_spark_active", spark.active)
            } else if (step === 8) {
                t.check("tst_ui_entrances_shown", slash.reveal === 1 && mat.reveal === 1 && unf.reveal === 1 && !slash.animating && !mat.animating && !unf.animating,
                        slash.reveal + " " + mat.reveal + " " + unf.reveal)
                t.check("tst_ui_spark_one_shot", !spark.active)
                slash.shown = false
            } else if (step === 11) {
                t.check("tst_ui_entrance_hides", slash.reveal === 0 && !slash.animating, slash.reveal)
                t.check("tst_ui_gauge_levels", gauge.levelColor(0.5) === Theme.paper && gauge.levelColor(0.9) === Theme.amber && gauge.levelColor(0.97) === Theme.you)
                tick.running = false
                t.done()
            }
        }
    }
}
