import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./services/hunter"
import "./modules/hunter"

// The panel with a stand-in for hunter.py: read, report, add, a refusal, news, the locked screen, disconnecting.
ShellRoot {
    QsTest { id: t }
    HunterContent { id: h; width: 440; height: 700 }
    property var finished: []
    property var news: []
    property var refused: []
    Connections { target: Hunter; function onQuestCompleted(id, title) { finished.push(id + title) } function onNews(e) { news.push(e.kind) } function onRefused(a) { refused.push(a[1]) } }
    FileView { id: log; path: Quickshell.shellDir + "/calls"; blockLoading: true; printErrors: false }
    function calls() { log.reload(); log.waitForJob(); return log.text().trim().split("\n") }
    property int step: 0
    property int count: 0
    Timer {
        id: tick; interval: 200; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 5) {
                t.check("tst_hunter_starts_from_the_saved_copy", Hunter.connected && calls()[0] === "--workouts show", calls().join("|"))
                Hunter.sync()
            } else if (step === 10) {
                t.check("tst_hunter_view", h.v.rank === "C" && h.v.left === 2 && h.v.level === 23 && h.v.streak === 3, JSON.stringify(h.v))
                t.check("tst_hunter_stuck_work_shows", h.v.queue.length === 1 && h.v.queue[0].state === "aside")
                Hunter.reportDone("a"); Hunter.addQuest("Call home")
            } else if (step === 17) {
                const c = calls()
                t.check("tst_hunter_saves_then_sends", c.indexOf("--workouts add Call home") === c.indexOf("--workouts done a") + 1 && c[c.length - 1] === "--workouts sync", c.join("|"))
                t.check("tst_hunter_reported", h.v.left === 1 && h.v.list[0].state === "waiting", JSON.stringify(h.v.list))
                t.check("tst_hunter_news_once", finished.join() === "wWater the plants" && news.join() === "finished,level", finished.join() + news.join())
                Hunter.addQuest("refuse me")
            } else if (step === 22) {
                t.check("tst_hunter_refusal_is_said_and_given_back", h.note === "Not like that." && refused.join() === "refuse me", h.note)
                Bus.locked = true
                count = calls().length
                Hunter.sync()
            } else if (step === 25) {
                t.check("tst_hunter_silent_while_locked", calls().length === count)
                Bus.locked = false
                Hunter.refresh()
                t.check("tst_hunter_not_more_than_once_a_minute", !Hunter.busy)
                Hunter.disconnect(true)
            } else if (step === 30) {
                t.check("tst_hunter_disconnected", !h.v.connected && h.v.offline && calls().indexOf("--workouts disconnect --yes") > 0, JSON.stringify(h.v))
                tick.running = false
                t.done()
            }
        }
    }
}
