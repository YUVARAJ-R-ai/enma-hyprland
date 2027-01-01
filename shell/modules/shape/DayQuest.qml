import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services.hunter
import "shape.js" as S

// Today's one quest (design section 9): offered once a day, kept until done, reasons for "later" stored on this computer.
Item {
    id: dq

    property date now
    property var saved: null
    property bool ready: false
    readonly property string key: S.day(now)
    readonly property var pick: ready ? S.today(saved, Hunter.view.stale ? null : Hunter.view.quests, key) : { quest: null, offer: false }
    readonly property var quest: pick.quest
    readonly property bool started: !!saved && saved.day === key && saved.state === "started"
    readonly property bool offer: pick.offer
    readonly property string file: Paths.state + "/quest-today.json"
    readonly property bool reportable: Hunter.view.canQuest   // there is a key that may report it
    signal won(string title)


    function put(state) {
        saved = { day: key, id: quest.id, title: quest.title, state: state }
        store.setText(JSON.stringify(saved) + "\n")
    }
    function offered() { if (quest) put("offered") }
    function start() { if (quest) put("started") }
    function later(reason) {
        if (!quest) return
        // appended by a shell so a crash can never lose earlier lines
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf %s "$2" >> "$1/quest-later.jsonl"', "sh", Paths.state, S.reasonLine(new Date(), quest, reason)])
        put("later")
    }
    function done() {
        if (!quest || !reportable) return
        const q = quest
        Hunter.reportDone(q.id)
        put("done")
        won(q.title)
    }
    Connections {   // finished somewhere else (Hunter itself, an agent)
        target: Hunter
        function onQuestCompleted(id, title) {
            if (dq.saved && dq.saved.day === dq.key && dq.saved.id === id && dq.saved.state !== "done") {
                dq.saved = Object.assign({}, dq.saved, { state: "done" })
                store.setText(JSON.stringify(dq.saved) + "\n")
                dq.won(title)
            }
        }
    }
    FileView {
        id: store
        path: dq.file
        atomicWrites: true
        printErrors: false
        onLoaded: { try { dq.saved = JSON.parse(text()) } catch (e) { dq.saved = null } dq.ready = true }
        onLoadFailed: dq.ready = true
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", Paths.state])
}
