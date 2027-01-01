pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.core
import qs.services.agents
import qs.services.orca
import qs.services.hypr
import qs.services.media
import qs.services.pomodoro
import qs.services.web
import "../../services/web/web.js" as W
import "shape.js" as S

// The living shape (design section 2): a small shape with the time and one status that grows into the menu, an agent's
// question or today's quest, and says briefly what the volume, the brightness or an opening app is doing.
// Its look comes from the world: plated (Suit.qml) or made of one surface (Front.qml).
Item {
    id: root

    readonly property string moduleId: "shape"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    property bool dryRun: false
    property bool blocked: false                 // a fullscreen window is in front: don't open by itself
    signal ran(var item)

    // ---- state ----
    property string kind: "rest"                 // rest | menu | ask | quest | later
    property string view: "menu"                 // what is written on the panel (stays while it fades)
    property string next: ""                     // opens as soon as this one is closed
    property bool closing: false
    property bool shown: false                   // the words are visible
    property real m: 0                           // 0 closed .. 1 open
    property real beat: 0                        // 1 -> 0 after a change; the shape swells with it
    readonly property bool open: kind !== "rest" && !closing
    property bool touched: false                 // the owner opened or clicked a question: Esc and the keyboard are for it now
    readonly property bool wantsKeys: open && (kind === "menu" || kind === "later" || touched)
    readonly property bool still: kind === "rest" && !level && !opening && !celebrating && !desk
    readonly property alias hit: hit             // the part that takes clicks

    readonly property string shape: Theme.shape
    readonly property bool plated: shape === "suit" || shape === "plates"
    readonly property real cx: width / 2
    readonly property var pad: shape === "suit" ? [46, 60, 84] : plated ? [46, 52, 84] : [32, 28, 62]     // side, top, bottom
    readonly property real wide: view !== "menu" ? 0 : plated ? 184 : 170      // the menu is wider than a question; its pages are 856 wide in every world
    readonly property Item page: view === "menu" ? menu : view === "ask" ? ask : view === "quest" ? questView : laterView
    readonly property real panelH: Math.max(plated ? 236 : 150, Math.round(page.implicitHeight) + pad[1] + pad[2])
    readonly property real half: plated ? (shape === "suit" ? 168 : 150) : small
    property real small: Math.min(230, Math.max(92, (level ? 150 : restRow.implicitWidth / 2 + lead / 2 + 16)))
    Behavior on small { NumberAnimation { duration: Theme.motion.swing; easing.type: Easing.OutExpo } }
    readonly property real lead: ({ parchment: 34, web: 28, ink: 22, poster: 20, wash: 18 })[shape] || 20     // room for the mark

    function show(k, at) {   // at: the menu's page
        if (k === "ask" && !question) return
        if ((k === "quest" || k === "later") && !day.quest) return
        if (kind === k && !closing) return
        if (kind !== "rest" && kind !== k) { next = k; if (!closing) close(); return }
        closeAnim.stop()
        closing = false
        level = null
        touched = false                          // one that opens by itself never takes the keyboard from an app
        forceActiveFocus()
        kind = k
        view = k
        if (k === "menu") menu.reset(at)
        if (k === "later") laterView.focusLine()
        openAnim.restart()
        Sounds.play("draw")
    }
    function close() {
        if (kind === "rest" || closing) return
        closing = true
        shown = false
        openAnim.stop()
        closeAnim.restart()
    }
    function toggle() { open && kind === "menu" ? close() : show("menu") }
    function turnTo(at) {   // the same key opens the page and closes it
        if (!open || kind !== "menu") show("menu", at)
        else if (menu.page === at && !menu.finding) close()
        else menu.go(at)
    }
    function dismiss() {
        if (kind === "ask" && question) later(question)   // Esc means later, or it would open again at once
        next = ""
        close()
    }

    ParallelAnimation {
        id: openAnim
        // rule-exception: R7 the whole assembly (mockup T_M); each piece in it moves 230-430 ms
        NumberAnimation { target: root; property: "m"; to: 1; duration: S.OPEN[root.shape] || 700 }
        SequentialAnimation {
            PauseAnimation { duration: S.WORDS[root.shape] || 330 }
            ScriptAction { script: root.shown = true }
        }
    }
    SequentialAnimation {
        id: closeAnim
        PauseAnimation { duration: Theme.motion.fade / 2 }
        NumberAnimation { target: root; property: "m"; to: 0; duration: Theme.motion.whisper }
        ScriptAction {
            script: {
                root.kind = "rest"          // before closing: the other way round it is open again for a moment
                root.closing = false
                const n = root.next
                root.next = ""
                if (n) root.show(n)
                else root.offer()
            }
        }
    }
    function pulse() { beatAnim.restart() }
    // rule-exception: R7 the mockup's pulse: one soft swell of 900 ms
    NumberAnimation { id: beatAnim; target: root; property: "beat"; from: 1; to: 0; duration: 900 }
    readonly property real pu: Math.sin(beat * Math.PI)
    Connections { target: Worlds; function onCommitted() { root.pulse() } }

    // ---- agents ----
    property var put: []                         // questions the owner chose to answer later
    readonly property var questions: Agents.pending.map(r => ({ id: r.id, approval: true, from: r.agent + ", one of your agents",
            title: "May it " + Agents.words(r) + "?" }))
        .concat(Orca.crew.filter(c => c.state === "needs").map(c => ({ id: c.handle, from: c.project + ", one of your agents", title: c.title && c.title !== c.project ? "“" + c.title + "” is waiting for your answer" : "It is waiting for your answer" })))
    readonly property var question: questions.find(q => put.indexOf(q.id) < 0) || questions[0] || null
    readonly property string questionId: question && put.indexOf(question.id) < 0 ? question.id : ""
    onQuestionIdChanged: offer()
    onQuestionsChanged: {
        put = put.filter(i => questions.some(q => q.id === i))   // asked again later: it may open again
        if (kind === "ask" && !questions.length) close()
    }
    function later(q) { put = put.concat([q.id]); if (q.approval) Agents.later(q.id) }
    function answer(id) {
        const q = question
        if (!q) return
        if (id === "allow") Agents.approve(q.id)
        else if (id === "deny") Agents.deny(q.id)
        else if (id === "open") { put = put.concat([q.id]); if (!dryRun) Orca.focus(q.id) }
        else later(q)
        if (!questionId) close()
    }

    // ---- today's quest ----
    DayQuest { id: day; now: clock.date; onWon: { root.celebrating = true; root.dismiss(); party.restart(); cheer.restart() } }
    property alias quest: day
    property bool celebrating: false
    property bool awake: false
    Timer { interval: 1500; running: true; onTriggered: { root.awake = true; root.offer() } }   // let the world arrive first
    Timer { id: cheer; interval: Theme.motion.swing; onTriggered: { root.pulse(); burst.play(0, 0) } }   // once the panel is back in its place
    Timer { id: party; interval: 3200; onTriggered: root.celebrating = false }
    readonly property bool questDue: awake && day.offer && opts.quest !== false
    onQuestDueChanged: Qt.callLater(offer)   // offering changes what is due
    onBlockedChanged: offer()

    // Opens by itself for a question, or for the quest, but only from rest and never over what the owner is doing here.
    function offer() {
        if (kind !== "rest") return
        if (questionId) show("ask")
        else if (questDue && !blocked) { day.offered(); show("quest") }
    }

    // ---- short messages ----
    property var level: null                     // { name, value }
    property string opening: ""
    function setLevel(l) { if (kind !== "rest") return; level = l; levelTimer.restart() }
    function openingApp(name) { if (!name) return; opening = name; openingTimer.restart() }
    function windowOpened() { if (opening) settle.restart() }
    property int desk: 0                         // the desktop just entered, said for a moment
    function arrived(id) { if (id > 0 && kind === "rest") { desk = id; deskTimer.restart() } }
    Timer { id: deskTimer; interval: 1500; onTriggered: root.desk = 0 }
    Timer { id: levelTimer; interval: 1500; onTriggered: root.level = null }
    Timer { id: openingTimer; interval: 6000; onTriggered: root.opening = "" }
    Timer { id: settle; interval: 250; onTriggered: root.opening = "" }

    readonly property var battery: UPower.displayDevice
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var status: S.status({
        needs: questions.length,
        battery: battery && battery.ready && battery.isLaptopBattery ? { pct: Math.round(battery.percentage * 100), discharging: battery.state === UPowerDeviceState.Discharging } : null,
        timer: Pomodoro.line,
        quest: opts.quest !== false && day.quest ? day.quest.title : "",
        song: Media.playing ? Media.title : "",
        date: Qt.formatDate(clock.date, "ddd d MMM")
    })
    // the cockpit's clock setting; "h" alone means 24 hours in Qt, so AM/PM is asked for and cut off
    readonly property string hour: ((Settings.module("bar") || {}).options || {}).clock24h ? Qt.formatTime(clock.date, "HH:mm") : Qt.formatTime(clock.date, "h:mm AP").split(" ")[0]
    readonly property string leftText: level ? level.name : opening ? "Opening" : celebrating ? "Quest" : desk ? "Desktop" : hour
    readonly property string rightText: level || opening || celebrating || desk || status.kind === "ask" || opts.says === "news" || opts.says === undefined ? said : opts.says === "date" ? Qt.formatDate(clock.date, "ddd d MMM") : ""
    readonly property string said: level ? (level.muted ? "Muted" : Math.round(level.value * 100) + "%") : opening ? opening : celebrating ? "done" : desk ? String(desk) : status.text

    // ---- doing things ----
    function act(item) {
        ran(item)
        if (item.kind === "app") { openingApp(item.label); if (!dryRun) item.entry.execute() }
        else if (item.kind === "window") Hypr.dispatch("focuswindow address:0x" + String(item.address).replace(/^0x/, ""))
        else if (item.kind === "world") Bus.send("world", "set", item.id)
        else if (item.kind === "panel") Bus.send(item.target, item.action, item.arg)
        else if (item.kind === "desk") Hypr.dispatch("workspace " + item.id)
        else if (item.kind === "web") go(item)
        dismiss()
    }
    function go(item) {
        const w = item.q ? null : W.open(item.id, Hyprland.toplevels.values.map(t => ({ address: t.address, cls: (t.lastIpcObject || {}).class })))
        if (item.id === "study" && !Pomodoro.running) Pomodoro.toggle()
        if (w) { Hypr.dispatch("focuswindow address:0x" + String(w.address).replace(/^0x/, "")); return }
        if (item.id !== "lens") openingApp(item.label)
        if (!dryRun) Web.open(item.id, item.q)
    }
    function tapStatus() {
        if (kind !== "rest") { dismiss(); return }
        if (status.kind === "ask") { put = []; show("ask"); touched = true }
        else if (status.kind === "music") Bus.send("music", "toggle")
        else show("menu")
    }
    Connections {
        target: Bus
        function onRequest(target, action, arg) {
            if (target !== "shape") return
            if (action === "toggle") root.toggle()
            else if (action === "open" || action === "music") root.show("menu")
            else if (action === "page") root.turnTo(String(arg || "home"))
            else if (action === "close") root.dismiss()
            else if (action === "ask") { root.put = []; root.show("ask"); root.touched = true }
            else if (action === "opening") root.openingApp(String(arg || ""))
            else if (action === "level") root.setLevel(arg)
        }
    }

    // ---- out of the way ----
    // With a window in its place the shape sinks to a thin line at the edge; the pointer, a key or news bring it back.
    property bool covered: false                 // a window is where the shape rests
    property bool near: false                    // the pointer is on it (or left a moment ago)
    property bool news: false                    // a short look: a new song, a low battery
    readonly property bool sunk: covered && opts.hide !== "never" && still && !near && !news && PanelFocus.panel === null   // an open panel stands on it
    property real lift: sunk ? 1 : 0             // 0 up .. 1 sunk
    Behavior on lift { NumberAnimation { duration: Theme.motion.swing; easing.type: Easing.OutCubic } }
    readonly property string song: status.kind === "music" || status.kind === "battery" ? status.text : ""
    onSongChanged: if (song && awake) { news = true; newsTimer.restart() }
    Connections { target: Pomodoro; function onChanged() { root.news = true; newsTimer.restart() } }
    Timer { id: newsTimer; interval: 3500; onTriggered: root.news = false }
    Timer { id: leaveTimer; interval: 500; onTriggered: root.near = hover.hovered }
    readonly property alias line: line

    // ---- drawing ----
    Item {
        id: body
        anchors.fill: parent
        visible: root.lift < 1
        opacity: 1 - root.lift
        transform: Translate { y: root.lift * (root.plated ? 90 : 62) }
        Loader {
            id: metal
            active: root.plated
            x: root.cx - width / 2
            y: root.height - height - 13 + 16
            sourceComponent: Suit { kit: root.shape; wide: root.wide; panelH: root.panelH; m: root.m; pu: root.pu; level: root.level && !root.level.muted ? root.level.value : root.level ? 0 : -1 }
        }
        Loader {
            active: !root.plated
            x: root.cx - width / 2
            y: root.height - height
            sourceComponent: Front { shape: root.shape; wide: root.wide; panelH: root.panelH; half: root.half; m: root.m; pu: root.pu }
        }

        MouseArea { x: hit.x; y: hit.y; width: hit.width; height: hit.height; enabled: root.open; onClicked: { root.touched = true; root.forceActiveFocus() } }

        Item {   // what is always written on the small shape
            id: rest
            x: root.cx - root.half
            y: root.height - (root.shape === "suit" ? 59 : 55)
            width: root.half * 2
            height: 42

            // plated: the heart sits in the middle, words on both plates
            Words {
                visible: root.plated
                x: root.shape === "suit" ? 32 : 22
                width: root.half - x - 44
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: root.leftText
                font.pixelSize: 17; heavy: 600
            }
            Row {
                visible: root.plated
                x: root.half + 46 + Math.max(0, (room - implicitWidth) / 2)
                readonly property real room: root.half - 46 - (root.shape === "suit" ? 16 : 14)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Cover { visible: root.withCover; size: 24 }
                Words {
                    width: Math.min(implicitWidth, parent.room - (root.withCover ? 30 : 0))
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: root.rightText
                    font.pixelSize: 15; opacity: .9
                }
            }
            Row {   // one surface: a mark, then everything in a row
                id: restRow
                visible: !root.plated
                x: (parent.width - implicitWidth) / 2 + root.lead / 2
                height: parent.height
                spacing: 12
                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.leftText
                    font.pixelSize: 18; heavy: 600
                }
                Item {
                    visible: root.level !== null
                    width: 112; height: parent.height
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5; color: Qt.alpha(Theme.paper, .18) }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5; color: Theme.hot
                        transform: Scale { xScale: root.level && !root.level.muted ? Math.max(0, Math.min(1, root.level.value)) : 0; Behavior on xScale { NumberAnimation { duration: Theme.motion.fade } } }
                    }
                }
                Cover { visible: root.withCover; anchors.verticalCenter: parent.verticalCenter; size: 26 }
                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 250)
                    elide: Text.ElideRight
                    text: root.rightText
                    font.pixelSize: 15; opacity: .85
                }
            }
            MouseArea {
                anchors.fill: parent
                anchors.bottomMargin: -14   // down to the edge of the screen, where the pointer stops
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: "Open the panel"
                onClicked: mouse => {
                    const right = root.plated ? mouse.x > root.half + 40 : mouse.x > restRow.x + 56
                    if (root.kind === "rest" && right) root.tapStatus()
                    else root.kind === "rest" ? root.show("menu") : root.dismiss()
                }
            }
        }
    }
    Row {   // which desktop: one short line each, the one on screen long. It stays when the shape sinks; warm when somebody waits.
        id: line
        spacing: 5
        x: root.cx - width / 2
        y: root.height - 7
        visible: root.kind === "rest"
        Repeater {
            model: S.desks(Hypr.existingIds(), Hypr.focusedWorkspaceId)
            Rectangle {
                required property var modelData
                width: modelData.on ? 64 : 22; height: 5; radius: 2.5
                color: modelData.on ? (root.questions.length ? Theme.you : Theme.accent) : Theme.paper
                border { width: 1; color: Qt.alpha(Theme.ink, .6) }
            }
        }
    }
    readonly property bool withCover: Media.playing && Media.art !== "" && !level && !opening && !celebrating && !desk && (status.kind === "music" || status.kind === "quest")
    component Cover: Image {
        property int size: 26
        width: size; height: size
        source: visible ? Media.art : ""
        sourceSize { width: 64; height: 64 }
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Bus.send("music", "toggle") }
    }

    Item {
        id: panel
        x: root.cx - 290 - root.wide + root.pad[0]
        y: root.height - 13 - root.panelH + root.pad[1]
        width: 580 + 2 * root.wide - 2 * root.pad[0]
        height: root.panelH - root.pad[1] - root.pad[2]
        visible: opacity > 0
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.shown ? Theme.motion.whisper : Theme.motion.fade } }
        transform: Translate { y: root.shown ? 0 : 10; Behavior on y { NumberAnimation { duration: root.shown ? Theme.motion.brush : Theme.motion.whisper; easing.type: Easing.OutExpo } } }

        Rectangle {   // plates have seams and rays: quiet them where words sit
            visible: root.plated && root.view === "menu"
            anchors { fill: menu; margins: -10 }
            radius: Math.min(16, Theme.radius)
            color: Qt.alpha(Theme.ink, .62)
        }
        MenuView {
            id: menu
            width: parent.width
            visible: root.view === "menu"
            active: root.kind === "menu"
            dryRun: root.dryRun
            quest: day.quest
            questStarted: day.started
            questReportable: day.reportable
            onAct: item => root.act(item)
            onQuestStart: { day.start(); root.dismiss() }
            onQuestDone: day.done()
            onDismiss: root.dismiss()
        }
        AskView {
            id: ask
            width: parent.width
            visible: root.view === "ask"
            agent: true
            property var q: null
            Connections { target: root; function onQuestionChanged() { if (root.question) ask.q = root.question } }   // keeps its words while it closes
            from: q ? q.from : ""
            title: q ? q.title : ""
            note: q && q.approval ? "Allowing lasts for this agent's session." : ""
            answers: q && q.approval ? [{ id: "allow", text: "Allow" }, { id: "deny", text: "Deny" }, { id: "later", text: "Later", quiet: true }] : [{ id: "open", text: "Answer in Orca" }, { id: "later", text: "Later", quiet: true }]
            onAnswered: id => root.answer(id)
        }
        AskView {
            id: questView
            width: parent.width
            visible: root.view === "quest"
            property var q: day.quest
            from: "Today's quest"
            title: q ? q.title : ""
            answers: [{ id: "start", text: "Start" }, { id: "later", text: "Later", quiet: true }]
            onAnswered: id => { if (id === "start") { day.start(); root.dismiss(); root.pulse() } else root.show("later") }
        }
        AskView {
            id: laterView
            width: parent.width
            visible: root.view === "later"
            writing: true
            from: "Later is fine"
            title: "What gets in the way?"
            answers: [{ id: "No time right now", text: "No time right now" }, { id: "Too big to start", text: "Too big to start" }, { id: "Not the right day", text: "Not the right day" }]
            onAnswered: id => { day.later(id); root.dismiss() }
            onWrote: text => { day.later(text); root.dismiss() }
        }
    }
    Spark { id: burst; x: root.cx; y: root.height - 34; scale: 3; color: root.plated ? Theme.accent : Theme.hot }

    Item {   // takes clicks: the small shape, or the whole panel
        id: hit
        readonly property bool big: root.kind !== "rest"
        readonly property real over: root.plated && big ? 45 : 0
        // The edge below the shape counts too: a pointer pushed to the edge keeps it up and can click it.
        HoverHandler { id: hover; onHoveredChanged: if (hovered) { leaveTimer.stop(); root.near = true } else leaveTimer.restart() }
        width: big ? (root.plated ? 660 : 580) + 2 * root.wide : root.half * 2
        height: root.sunk ? 3 : (big ? root.panelH + over : 44) + 12
        x: root.cx - width / 2
        y: root.height - height
    }
    Keys.onEscapePressed: dismiss()
}
