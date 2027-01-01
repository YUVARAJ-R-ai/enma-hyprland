import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/pomodoro"
import "./services/notifs"
import "./services/hypr"
import "./services/focus"

// The Pomodoro with its real clock: a saved round ends, says so, holds and lets go of messages, and is saved again.
ShellRoot {
    QsTest { id: t }
    property var got: []
    property var ends: []
    Connections { target: Notifs; function onDelivered(item) { got.push(item) } }
    Connections { target: Pomodoro; function onEnded(phase) { ends.push(phase) } }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 4) {
                t.check("tst_pomodoro_starts_off", Pomodoro.ready && !Pomodoro.on && Pomodoro.clock === "25:00", Pomodoro.clock)
                Pomodoro.skip(); Pomodoro.add(5)
                t.check("tst_pomodoro_off_ignores_other_keys", !Pomodoro.on)
                Pomodoro.toggle()
                t.check("tst_pomodoro_runs", Pomodoro.holding && Pomodoro.line.text === "Focus 25m", Pomodoro.line.text)
                Notifs.ingest({ appName: "Steam", summary: "Sale", body: "", urgency: 1 })
                Hypr.workspaceSwitched(2)
                Focus.observe("firefox", "cats - YouTube")
                t.check("tst_pomodoro_holds_messages", Notifs.held.length === 1 && got.length === 0, Notifs.held.length)
                Pomodoro.put(Object.assign({}, Pomodoro.state, { until: Date.now() + 700 }))
            } else if (step === 16) {
                t.check("tst_pomodoro_ends_once", ends.join() === "focus", ends.join())
                t.check("tst_pomodoro_waits_for_the_break", !Pomodoro.running && Pomodoro.line.waiting && Pomodoro.state.done === 1, JSON.stringify(Pomodoro.state))
                t.check("tst_pomodoro_says_so", got.length === 1 && got[0].summary === "Time for a break" && got[0].body.indexOf("5 minutes") === 0, JSON.stringify(got.map(g => g.summary + g.body)))
                t.check("tst_pomodoro_lets_messages_go", Notifs.held.length === 0)
                const f = Registry.readJson(Paths.state + "/pomodoro.json")
                t.check("tst_pomodoro_saved", f.ok && f.value.phase === "short", f.error)
                Pomodoro.watched = true
                Pomodoro.toggle()
            } else if (step === 28) {
                t.check("tst_pomodoro_counts_seconds_when_watched", Pomodoro.clock === "4:59" || Pomodoro.clock === "4:58", Pomodoro.clock)
                t.check("tst_pomodoro_break_holds_nothing", !Pomodoro.holding)
                Pomodoro.stop()
                t.check("tst_pomodoro_stop_keeps_the_count", !Pomodoro.on && Pomodoro.state.done === 1)
                tick.running = false
                t.done()
            }
        }
    }
}
