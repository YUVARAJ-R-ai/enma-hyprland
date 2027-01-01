import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/phone"

// No KDE Connect installed (before patch 08): one failed start, then the presence check stops.
ShellRoot {
    QsTest { id: t }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) t.check("tst_phone_missing_first_try", Phone.missing === false)  // starts the service
            else if (step === 4) Phone.refresh()   // the second try finds the first never ran
            else if (step === 8) {
                t.check("tst_phone_missing_gives_up", Phone.missing === true, "missing=" + Phone.missing)
                t.check("tst_phone_missing_not_available", Phone.available === false)
                tick.running = false
                t.done()
            }
        }
    }
}
