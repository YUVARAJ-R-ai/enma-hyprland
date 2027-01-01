pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.core
import qs.services.notifs

// Delivery (spec 5.2) without windows, so it can be tested offscreen. Notify.qml places the three
// layers: Raven scrolls bottom-right, the System window in the centre (only if chosen), Whispers at the bottom edge.
Item {
    id: root

    readonly property string moduleId: "notify"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property int timeoutMs: Math.max(2, opts.timeout || 6) * 1000
    property var ravens: []          // cards: { key, title, lines:[{who,count,latest}], item }
    property var system: null         // one System window at a time; newest wins
    property var whisper: null
    property int keys: 0
    onRavensChanged: if (replying && !ravens.some(r => r.key === replying)) replying = 0   // never keep the keyboard for a card that is gone
    readonly property bool hasRavens: ravens.length > 0
    readonly property alias spark: spark
    readonly property alias roostArea: roost
    readonly property alias systemArea: sysCard
    property int replying: 0          // key of the card being answered

    function show(item) {
        if (item.style === "system") system = item
        else if (item.style === "whisper") whisper = item
        else if (!ravens.some(r => r.item && r.item.id === item.id))   // a card still on screen shows the new words by itself
            ravens = [{ key: ++keys, title: item.appName, lines: [{ who: item.appName, count: 1, latest: item.summary }], body: item.body, item: item }].concat(ravens).slice(0, 4)
    }
    function landScroll(s) {
        ravens = [{ key: ++keys, title: s.title, lines: s.lines, body: "", item: null }].concat(ravens).slice(0, 4)
    }
    function dropRaven(key, px, py) {
        const c = ravens.find(r => r.key === key)
        if (c && c.item) Notifs.dismiss(c.item.id)
        ravens = ravens.filter(r => r.key !== key)
        if (px !== undefined) spark.play(px, py)
    }
    function openRaven(key, index, px, py) {
        const c = ravens.find(r => r.key === key)
        if (c && c.item) Notifs.open(c.item.id, index)
        dropRaven(key, px, py)
    }
    function closeSystem(invokeIndex) {
        if (system && invokeIndex >= 0) Notifs.open(system.id, invokeIndex)
        system = null
    }

    Connections {
        target: Notifs
        function onDelivered(item) { root.show(item) }
        function onRavens(s) { root.landScroll(s) }
    }

    // Messages: cards in the world's own material (a scroll in Thrones, a poster in One Piece), newest on top.
    Column {
        id: roost
        anchors { bottom: parent.bottom; right: parent.right; bottomMargin: 34; rightMargin: 36 }
        width: 430
        spacing: 34

        Repeater {
            model: ScriptModel { values: root.ravens; objectProp: "key" }   // keeps the cards already shown

            Entrance {
                id: card
                required property var modelData
                readonly property var item: modelData.item ? Notifs.history.find(i => i.id === modelData.item.id) || modelData.item : null   // as its app last wrote it
                readonly property bool canReply: !!(item && item.hasReply)
                readonly property bool agent: !!item && (item.kind === "agent" || item.kind === "quest")
                readonly property color tone: agent ? Theme.agent : Theme.you
                readonly property var acts: {
                    const i = item
                    if (!i || canReply) return []
                    if (i.go) return ["View"]
                    if (agent && !i.actions.length) return ["View"]
                    return i.actions.map((a, n) => a || (n === 0 ? "View" : "")).filter(a => a).slice(0, 3)
                }
                width: roost.width
                height: Math.max(92, col.implicitHeight + 44) + (canReply ? 48 : acts.length ? 44 : 0)
                style: "unfurl"
                Component.onCompleted: shown = true

                Frame { anchors.fill: parent; accent: card.tone; mark: false }
                Rectangle {   // seal
                    width: 42; height: 42; radius: 21
                    rotation: -8
                    anchors { right: parent.right; rightMargin: 20; top: parent.top; topMargin: 24 }
                    color: card.agent ? Theme.agent : Theme.hot
                    border.color: Qt.darker(color, 1.4); border.width: 2
                    Text { anchors.centerIn: parent; text: card.agent ? "作" : "鴉"; font.family: Theme.fontKanji; font.weight: Font.Bold; font.pixelSize: 21; color: card.agent ? Theme.abyss : Theme.hotFg }
                }
                Column {
                    id: col
                    x: 24; y: 24
                    width: parent.width - 104
                    spacing: 4
                    Label { title: true; width: parent.width; elide: Text.ElideRight; text: card.modelData.title; font.pixelSize: 18; weight: 600; color: card.tone }
                    Repeater {
                        model: card.item ? [{ who: card.item.appName, count: 1, latest: card.item.summary }] : card.modelData.lines
                        Label {
                            required property var modelData
                            width: col.width
                            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                            text: (modelData.count > 1 ? modelData.who + " ×" + modelData.count + ": " : (card.item ? "" : modelData.who + ": ")) + modelData.latest
                            font.pixelSize: 18
                            weight: 600
                        }
                    }
                    Label {
                        visible: text.length > 0
                        width: col.width
                        maximumLineCount: 3
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        text: card.item ? card.item.body : card.modelData.body
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        const p = mapToItem(root, mouse.x, mouse.y)
                        if (mouse.button === Qt.LeftButton) root.openRaven(card.modelData.key, 0, p.x, p.y)
                        else root.dropRaven(card.modelData.key, p.x, p.y)
                    }
                }
                Row {
                    visible: card.acts.length > 0
                    anchors { left: parent.left; leftMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
                    spacing: 8
                    Repeater {
                        model: card.acts
                        Chip { required property string modelData; required property int index; text: modelData; accent: card.tone; active: index === 0; onClicked: root.openRaven(card.modelData.key, index) }
                    }
                    Chip { text: "Dismiss"; accent: card.tone; onClicked: root.dropRaven(card.modelData.key) }
                }
                Plate {   // reply (phone messages through KDE Connect, chat apps)
                    visible: card.canReply
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 22 }
                    height: 38
                    border.color: reply.activeFocus ? Theme.you : Qt.alpha(Theme.paper, 0.25)
                    TextInput {
                        id: reply
                        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        font.family: Theme.fontRead; font.pixelSize: 16; font.variableAxes: ({ "wght": 500 }); color: Theme.paper
                        onAccepted: { Notifs.reply(card.modelData.item.id, text); root.replying = 0; root.dropRaven(card.modelData.key) }
                        Keys.onEscapePressed: { root.replying = 0; focus = false }
                        Label { visible: !reply.text; anchors.verticalCenter: parent.verticalCenter; text: "Reply"; color: Theme.muted }
                    }
                    MouseArea { anchors.fill: parent; enabled: root.replying !== card.modelData.key; cursorShape: Qt.IBeamCursor; onClicked: { root.replying = card.modelData.key; reply.forceActiveFocus() } }
                }
                // Time's up: the card goes, the message stays in the notification centre. Not while you answer it.
                Timer { interval: root.timeoutMs; running: root.replying !== card.modelData.key; onTriggered: root.ravens = root.ravens.filter(r => r.key !== card.modelData.key) }
            }
        }
    }

    // System window (agents, quests, level-ups): blue, centre, one or two actions; Materialize.
    Entrance {
        id: sysCard
        anchors.centerIn: parent
        width: 540
        height: sysCol.implicitHeight + 52
        style: "materialize"
        shown: root.system !== null

        Frame { anchors.fill: parent; accent: Theme.agent }
        Column {
            id: sysCol
            x: 28; y: 26
            width: parent.width - 56
            spacing: 12
            Label { title: true; anchors.horizontalCenter: parent.horizontalCenter; text: root.system && root.system.kind === "quest" ? "Quest complete" : (root.system ? root.system.appName : ""); font.pixelSize: 19; weight: 600; color: Theme.agent }
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: root.system ? root.system.summary : ""; font.pixelSize: 20; color: Theme.paper }
            Label { visible: text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideRight; text: root.system ? root.system.body : ""; color: Theme.muted }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                Repeater {
                    model: root.system ? root.system.actions.slice(0, 2) : []
                    Chip { required property string modelData; required property int index; text: modelData; accent: Theme.agent; onClicked: root.closeSystem(index) }
                }
                Chip { text: "Dismiss"; accent: Theme.agent; onClicked: { spark.color = Theme.agent; spark.play(sysCard.x + sysCard.width - 30, sysCard.y + sysCard.height - 20); root.closeSystem(-1) } }
            }
        }
        Timer { interval: root.timeoutMs * 2; running: root.system !== null && !(root.system && root.system.urgent); onTriggered: root.closeSystem(-1) }
    }

    // Whispers: one line at the bottom edge, no popup.
    Entrance {
        id: whisperLine
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
        width: Math.min(parent.width - 40, line.implicitWidth + 52)
        height: 42
        style: "none"
        shown: root.whisper !== null
        Plate { anchors.fill: parent; k: 0.8; color: Theme.ink; border.width: 2; border.color: root.whisper && root.whisper.kind === "agent" ? Theme.agent : Theme.you }
        Label {
            id: line
            anchors.centerIn: parent
            text: root.whisper ? root.whisper.appName + ": " + root.whisper.summary : ""
            color: Theme.paper
        }
        Timer { interval: root.timeoutMs; running: root.whisper !== null; onTriggered: root.whisper = null }
    }

    Spark { id: spark; anchors.fill: parent }
}
