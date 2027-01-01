import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/notifs"
import "./services/flightlog"
import "./modules/center"

// Ledger groups and summary (model command, then plain fallback); Flight Log timeline + journal line.
ShellRoot {
    QsTest { id: t }
    CenterContent { id: c; width: 420; height: 700 }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 3) {
                t.check("tst_center_empty", c.summary === "Nothing waiting.", c.summary)
                Notifs.ingest({ appName: "Telegram", summary: "Hi", body: "", urgency: 1 })
                Notifs.ingest({ appName: "claude", summary: "Finished", body: "", urgency: 1 })
                Notifs.ingest({ appName: "Steam", summary: "Sale", body: "", urgency: 1 })
                t.check("tst_center_plain_summary", c.summary === "1 from people · 1 from the crew · 1 from the realm (muted)", c.summary)
                t.check("tst_center_ledger_groups", c.ledger.people.length === 1 && c.ledger.crew.length === 1 && c.ledger.muted === 1)
                c.summarize()
            } else if (step === 8) {
                t.check("tst_center_model_summary", c.summary === "Two agents done, mail can wait.", c.summary)
                c.tab = "Flight Log"
                FlightLog.journal("Shipped the cockpit.")
                c.showing = false
                t.check("tst_center_closed_builds_no_timeline", c.timeline.length === 0)
                c.showing = true
                t.check("tst_center_timeline_has_journal", c.timeline.length >= 4 && c.timeline[0].kind === "journal", JSON.stringify(c.timeline[0]))
                Notifs.ingest({ appName: "Mail", summary: "x", body: "", urgency: 1 })
                t.check("tst_center_summary_resets_to_plain", c.summary.indexOf("2 from the realm") !== -1, c.summary)
                tick.running = false
                t.done()
            }
        }
    }
}
