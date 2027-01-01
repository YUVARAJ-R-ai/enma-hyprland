import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/notifs"
import "./services/focus"
import "./modules/notify"

// Delivery styles: apps as raven scrolls, agents as the System window, people as whispers (seeded),
// held mail lands as one scroll at the break, dismiss throws a spark.
ShellRoot {
    QsTest { id: t }
    NotifyContent { id: n; width: 1280; height: 800 }
    component Sent: QtObject {   // what an app sent, as Quickshell hands it over
        property string summary; property string body; property int urgency: 1
        property var hints: ({}); property var actions: []; property bool expired: false
        signal closed(int reason)
        function expire() { expired = true; closed(1) }
        function dismiss() { closed(2) }
    }
    Sent { id: song; summary: "Song one" }
    Sent { id: old; summary: "Old" }
    property int step: 0
    property var sent: []
    Connections { target: Bus; function onRequest(target, action) { sent = sent.concat(target + " " + action) } }
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 3) {
                Notifs.ingest({ appName: "Steam", summary: "Sale", body: "50% off", urgency: 1 })
                t.check("tst_notify_app_is_raven", n.ravens.length === 1 && n.ravens[0].title === "Steam", JSON.stringify(n.ravens))
                Notifs.ingest({ appName: "claude", summary: "Finished", body: "scora · fix tests", urgency: 1, actions: ["Open"] })
                t.check("tst_notify_agent_is_system", n.system !== null && n.system.kind === "agent")
                Notifs.ingest({ appName: "Telegram", summary: "Hi", body: "", urgency: 1 })
                t.check("tst_notify_person_whisper_from_settings", n.whisper !== null && n.whisper.appName === "Telegram")
                Focus.observe("kitty", "nvim")
                Notifs.ingest({ appName: "Mail", summary: "Invoice", body: "", urgency: 1 })
                t.check("tst_notify_held_not_shown", n.ravens.length === 1 && Notifs.held.length === 1)
                Focus.observe("firefox", "docs")
                t.check("tst_notify_scroll_lands", n.ravens.length === 2 && n.ravens[0].item === null && n.ravens[0].lines[0].who === "Mail", JSON.stringify(n.ravens[0]))
                const k = n.ravens[1].key
                n.dropRaven(k, 100, 100)
                t.check("tst_notify_dismiss_spark", n.ravens.length === 1 && n.spark.active && Notifs.history.every(i => i.appName !== "Steam"))
                n.closeSystem(-1)
                Notifs.ingest({ appName: "Storehouse", summary: "Disk 90% full", body: "", urgency: 1, go: { panel: "storehouse" } })
                n.openRaven(n.ravens[0].key, 0)
                t.check("tst_notify_view_opens_the_panel", sent.join() === "storehouse open" && !n.ravens.some(r => r.title === "Storehouse"), sent.join())
                t.check("tst_notify_system_closes", n.system === null)
                n.ravens = []
                Notifs.take({ appName: "Spotify", summary: "Song one", body: "", ref: song })
                song.body = "Album"
            } else if (step === 5) {
                t.check("tst_notify_new_details_stay_quiet", Notifs.history[0].body === "Album" && n.ravens.length === 1, n.ravens.length)
                song.summary = "Song two"
            } else if (step === 7) {
                t.check("tst_notify_card_on_screen_changes_in_place", Notifs.history[0].summary === "Song two" && Notifs.history.filter(i => i.appName === "Spotify").length === 1 && n.ravens.length === 1, JSON.stringify(n.ravens))
                n.ravens = []
                song.summary = "Song three"
            } else if (step === 9) {
                t.check("tst_notify_new_title_shows_again", n.ravens.length === 1 && n.ravens[0].lines[0].latest === "Song three", JSON.stringify(n.ravens))
                Notifs.take({ appName: "Old", summary: "Old", ref: old })
                for (let i = 0; i < 199; i++) Notifs.ingest({ appName: "Many", summary: "n" + i })
                t.check("tst_notify_the_last_place_is_kept", !old.expired && Notifs.history.length === 200)
                Notifs.ingest({ appName: "Many", summary: "one more" })
                t.check("tst_notify_off_the_list_is_let_go", old.expired && Notifs.history.length === 200)
            } else if (step === 12) {
                t.check("tst_notify_spark_settles", !n.spark.active)
                tick.running = false
                t.done()
            }
        }
    }
}
