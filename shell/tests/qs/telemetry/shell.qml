import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/sys"
import "./modules/telemetry"

// Reads only while open; the IoT listener starts on open and stops on close.
ShellRoot {
    QsTest { id: t }
    TeleContent { id: tc; width: 440; height: 380 }
    Timer {
        interval: 400; running: true
        onTriggered: {
            t.check("tst_tele_idle_reads_nothing", Sys.watchers === 0 && !tc.listening)
            tc.opened()
            t.check("tst_tele_open_reads", Sys.watchers === 1 && tc.listening && Sys.mem.total > 0)
            tc.closed()
            t.check("tst_tele_close_stops", Sys.watchers === 0 && !tc.listening)
            t.done()
        }
    }
}
