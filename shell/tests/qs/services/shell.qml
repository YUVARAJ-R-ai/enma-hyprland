import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./services/sys"
import "./services/flightlog"
import "./services/focus"
import "./services/notifs"
import "./services/orca"
import "./services/hunter"
import "./services/storage"
import "./services/agents"
import "./services/phone"

// Services together, offscreen, with a fake Orca. No D-Bus, no Hyprland, temp state dirs.
ShellRoot {
    QsTest { id: t }
    property var got: []
    property var scrolls: []
    Connections { target: Notifs; function onDelivered(item) { got.push(item) } function onRavens(s) { scrolls.push(s) } }
    FileView { id: statusFile; path: Quickshell.shellDir + "/status.json"; atomicWrites: true }
    FileView { id: logFile; path: FlightLog.file(Date.now()); printErrors: false; blockLoading: true }
    property int step: 0
    property int notesBefore: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 2) {
                Sys.watch()
                t.check("tst_sys_reads_proc", Sys.mem.total > 0 && Sys.watchers === 1, JSON.stringify(Sys.mem))
                Sys.unwatch()
                t.check("tst_sys_unwatch_stops", Sys.watchers === 0)

                Focus.observe("kitty", "nvim")
                t.check("tst_focus_focused", Focus.focused && Focus.state === "focus")
                Notifs.ingest({ appName: "Steam", summary: "Sale", body: "", urgency: 1 })
                t.check("tst_notifs_app_held_while_focused", Notifs.held.length === 1 && got.length === 0, Notifs.held.length + "/" + got.length)
                Notifs.ingest({ appName: "claude", summary: "Needs your input", body: "", urgency: 1 })
                t.check("tst_notifs_agent_now", got.length === 1 && got[0].style === "raven" && got[0].urgent)
                Notifs.ingest({ appName: "Spotify", summary: "x", body: "", urgency: 2 })
                t.check("tst_notifs_urgent_gets_through", got.length === 2)
                Focus.observe("firefox", "cats - YouTube")
                t.check("tst_notifs_ravens_at_break", scrolls.length === 1 && scrolls[0].count === 1 && Notifs.held.length === 0, JSON.stringify(scrolls))
                t.check("tst_focus_drift", Focus.state === "drift" && Focus.label === "YouTube")
                t.check("tst_notifs_ledger", Notifs.ledger.realm.length === 2 && Notifs.ledger.crew.length === 1, Notifs.summary)
                Notifs.dnd = true
                Notifs.ingest({ appName: "codex", summary: "Finished", body: "", urgency: 1 })
                t.check("tst_notifs_dnd_holds_agents", Notifs.held.length === 1 && got.length === 2)
                Notifs.dnd = false

                t.check("tst_agents_read_free", Agents.requestApproval("r1", "claude", "screenshot", "", false) === "approved")
                t.check("tst_agents_desktop_needs_ok", Agents.requestApproval("r2", "claude", "type", "kitty", false) === "pending" && Agents.pending.length === 1)
                Agents.approve()
                t.check("tst_agents_approved", Agents.decisionOf("r2") === "approved" && Agents.requestApproval("r3", "claude", "click", "", false) === "approved")
                Agents.act("claude", "focus_window", "kitty")
                t.check("tst_agents_acting_blue", Agents.acting && Agents.activity.length === 1)
            } else if (step === 6) {
                t.check("tst_orca_crew_from_cli", Orca.crew.length === 2 && Orca.counts.working === 2, JSON.stringify(Orca.crew))
                statusFile.setText('{"version":2,"entries":{"t1:l1":{"hookEventName":"Stop"},"t2:l2":{"hookEventName":"Notification"}}}')
            } else if (step === 14) {
                notesBefore = got.length
                statusFile.setText('{"version":2,"entries":{"t1:l1":{"hookEv')   // Orca caught halfway through a write
            } else if (step === 17) {
                t.check("tst_orca_half_written_file_keeps_the_last", Orca.counts.finished === 1 && Orca.counts.needs === 1, JSON.stringify(Orca.counts))
                statusFile.setText('{"version":2,"entries":{"t1:l1":{"hookEventName":"Stop"},"t2:l2":{"hookEventName":"Notification"}}}')
            } else if (step === 24) {
                t.check("tst_orca_no_news_twice", got.length === notesBefore, got.length - notesBefore)
                t.check("tst_flightlog_today", FlightLog.today.some(e => e.kind === "drift") && FlightLog.today.some(e => e.kind === "agent"))
                FlightLog.today = [{ t: Date.now() - 2 * 86400000, kind: "drift", text: "old" }]
                FlightLog.log("system", "new", {})
                t.check("tst_flightlog_a_new_day", FlightLog.today.length === 1 && FlightLog.today[0].text === "new", JSON.stringify(FlightLog.today))
            } else if (step === 26) {
                t.check("tst_orca_event_driven_states", Orca.counts.finished === 1 && Orca.counts.needs === 1, JSON.stringify(Orca.counts))
                const agentNotes = got.filter(i => i.kind === "agent")
                t.check("tst_orca_events_become_notifications", agentNotes.length >= 3, got.map(i => i.appName + ":" + i.summary).join(" | "))
                logFile.reload()
                t.check("tst_flightlog_written", logFile.text().indexOf('"kind":"drift"') !== -1, logFile.text().substring(0, 200))
                t.check("tst_hunter_offline_unconfigured", !Hunter.connected && Hunter.view.offline && Hunter.note === "", Hunter.note)
                t.check("tst_storage_df", Storage.disks.length >= 1 && Storage.disks[0].size === 100000000000, JSON.stringify(Storage.disks))  // the runner's fake df, never the real disk
                t.check("tst_phone_absent", !Phone.available && Phone.devices.length === 0)
                tick.running = false
                t.done()
            }
        }
    }
}
