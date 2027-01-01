import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/agents"
import "./services/hunter"
import "./services/pomodoro"
import "./modules/shape"

// The living shape without a compositor: opening and closing, search and launch, an agent's question, today's quest,
// levels and "Opening ...". Drawing is checked by eye (tools/os-rise-shot).
ShellRoot {
    QsTest { id: t }
    property var did: []
    property var sent: []
    ShapeContent { id: s; width: 1240; height: 760; dryRun: true; onRan: i => did.push(i.label || i.target) }
    Connections { target: Bus; function onRequest(target, action, arg) { if (target !== "shape") sent.push(target + " " + action + (arg ? " " + arg : "")) } }
    property int keysTaken: 0          // a closing shape that asks for the keyboard again shuts whatever opened after it
    Connections { target: s; function onWantsKeysChanged() { if (s.wantsKeys) keysTaken++ } }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 3) {
                t.check("tst_shape_rests", s.kind === "rest" && s.m === 0 && s.hit.width < 300, s.kind)
                t.check("tst_shape_says_the_date", s.status.kind === "date" && s.rightText !== "", s.rightText)
                s.covered = true
                t.check("tst_shape_sinks", s.sunk && s.hit.height === 3 && s.hit.y + 3 === s.height, s.hit.height)
                s.setLevel({ name: "Volume", value: 0.4 })
                t.check("tst_shape_rises_for_news", !s.sunk)
                s.level = null
                s.arrived(2)
                t.check("tst_shape_says_which_desktop", s.leftText === "Desktop" && s.rightText === "2" && !s.sunk, s.rightText)
                s.desk = 0
                t.check("tst_shape_12h_like_the_cockpit", /^([1-9]|1[0-2]):\d\d$/.test(s.hour), s.hour)
                Bus.send("shape", "toggle")
                t.check("tst_shape_opens", s.kind === "menu" && s.wantsKeys)
                s.act({ kind: "world", id: "loki", label: "Loki" })
                s.act({ kind: "app", label: "Files" })
                t.check("tst_shape_acts", sent.indexOf("world set loki") >= 0 && did.indexOf("Files") >= 0, JSON.stringify(sent))
                t.check("tst_shape_opening", s.leftText === "Opening" && s.rightText === "Files")
                s.act({ kind: "web", id: "lens", label: "Lens" })
                t.check("tst_shape_lens_stays_off_the_picture", s.rightText === "Files" && did.indexOf("Lens") >= 0, s.rightText)
                s.act({ kind: "web", id: "study", label: "Study" })
                t.check("tst_shape_study_starts_a_round", Pomodoro.running && s.rightText === "Study", s.rightText)
                Pomodoro.stop()
                s.act({ kind: "desk", id: 3, label: "Desktop 3" })
                t.check("tst_shape_goes_to_a_desktop", did.indexOf("Desktop 3") >= 0)
                s.windowOpened()
            } else if (step === 14) {
                t.check("tst_shape_closes", s.kind === "rest" && s.m === 0 && s.opening === "", s.kind + s.m)
                t.check("tst_shape_takes_keys_once", keysTaken === 1, keysTaken)
                Bus.send("shape", "level", { name: "Volume", value: 0.4, muted: false })
                t.check("tst_shape_level", s.rightText === "40%" && !s.still)
                Agents.requestApproval("r1", "claude-1a2b", "type_text", "kitty", false)
                t.check("tst_shape_asks_without_keys", s.kind === "ask" && !s.wantsKeys && s.rightText === "1 waiting", s.kind + s.rightText)
            } else if (step === 24) {
                t.check("tst_shape_ask_open", s.shown && s.m === 1, s.m)
                s.touched = true
                t.check("tst_shape_ask_takes_keys_once_touched", s.wantsKeys)
                s.answer("allow")
                t.check("tst_shape_ask_answered", Agents.decisionOf("r1") === "approved")
            } else if (step === 34) {
                t.check("tst_shape_ask_closed", s.kind === "rest", s.kind)
                Agents.requestApproval("r2", "codex-1", "click", "at 5, 7", false)
                t.check("tst_shape_says_what_is_asked", s.question.title === "May it click at 5, 7?", s.question.title)
                t.check("tst_shape_asks_again", s.kind === "ask", s.kind)
                s.dismiss()
            } else if (step === 44) {
                t.check("tst_shape_esc_means_later", s.kind === "rest" && s.rightText === "1 waiting", s.kind)
                Agents.requestApproval("r3", "codex-3", "click", "at 9, 9", false)
                t.check("tst_shape_shows_the_newer_question", s.question.id === "r3" && Agents.pending[0].id === "r3", s.question.id)
                s.answer("allow")   // must answer the one on screen, not the one put off
                t.check("tst_shape_answers_what_it_shows", Agents.decisionOf("r3") === "approved" && Agents.decisionOf("r2") === "pending")
                Agents.deny("r2")
                const on = Qt.formatDate(new Date(), "yyyy-MM-dd")
                Hunter.accept({ connected: true, canQuest: true, note: "", queue: [], events: [], parts: { quests: { at: Date.now(), on: on, v: { done: 0, today_total: 2,
                    today: [{ id: "q1", title: "Read chapter 4" }, { id: "q2", title: "Run" }] } } } })
            } else if (step === 56) {
                t.check("tst_shape_offers_one_quest", s.kind === "quest" && s.quest.quest.title === "Read chapter 4" && !s.wantsKeys, s.kind)
                s.show("later")
            } else if (step === 74) {
                t.check("tst_shape_asks_why", s.kind === "later" && s.wantsKeys, s.kind)
                s.quest.later("Too big to start")
                s.dismiss()
            } else if (step === 84) {
                t.check("tst_shape_keeps_quest", s.kind === "rest" && s.rightText === "Read chapter 4", s.kind + s.rightText)
                const line = Registry.readJson(Paths.state + "/quest-later.jsonl")
                t.check("tst_shape_stores_reason", line.ok && line.value.reason === "Too big to start" && line.value.quest === "q1", line.error)
                const day = Registry.readJson(Paths.state + "/quest-today.json")
                t.check("tst_shape_stores_day", day.ok && day.value.state === "later", day.error)
                s.quest.start(); s.quest.done()
                t.check("tst_shape_celebrates", s.celebrating && s.quest.quest === null)
                tick.running = false
                t.done()
            }
        }
    }
}
