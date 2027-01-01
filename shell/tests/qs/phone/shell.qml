import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./services/phone"
import "./modules/phone"

ShellRoot {
    QsTest { id: t }
    PhoneContent { id: p; width: 380; height: 260 }
    FileView { id: log; path: Quickshell.env("OS_RISE_TMP") + "/kdc.log"; printErrors: false; blockLoading: true }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 4) {
                t.check("tst_phone_device", Phone.available && p.dev !== null && p.dev.name === "Pixel 7", JSON.stringify(Phone.devices))
                t.check("tst_phone_not_away", !Phone.away)
                Phone.ring()
            } else if (step === 8) {
                log.reload()
                t.check("tst_phone_ring_cmd", log.text().indexOf("-d abc123 --ring") !== -1, log.text())
                t.check("tst_phone_lock_defaults", p.opts.lockWhenAway === true && p.opts.unlockNear === false)
                tick.running = false
                t.done()
            }
        }
    }
}
