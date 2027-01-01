pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.core
import qs.services.notifs
import qs.services.flightlog

// Notification centre (spec 5.3): Ledger (people / crew / realm, app noise muted and counted, one
// summary line) and Flight Log (one timeline that doubles as the journal). Works offline: without a
// summary command the summary is the plain count line.
Item {
    id: root

    readonly property string moduleId: "center"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property var tabs: opts.tabs === "ledger" ? ["Ledger"] : opts.tabs === "flightlog" ? ["Flight Log"] : ["Ledger", "Flight Log"]
    property string tab: tabs[0]
    property string modelSummary: ""
    readonly property string summary: modelSummary || Notifs.summary
    readonly property var ledger: Notifs.ledger
    property bool showing: true          // on screen: only then is the timeline built
    readonly property var timeline: showing && tab === "Flight Log" ? FlightLog.today.slice().reverse() : []
    readonly property var glyphs: ({ notif: "鴉", commit: "作", agent: "◆", drift: "遊", focus: "学", quest: "鍛", journal: "記", system: "·", storage: "蔵" })

    signal leave()                    // the owner goes to where a message came from: make room

    onTabsChanged: if (tabs.indexOf(tab) === -1) tab = tabs[0]

    // Ask the configured model for a one-line summary; any failure keeps the plain line.
    function summarize() {
        if (!opts.summaryCommand || summarizer.running || !Notifs.history.length) return
        const text = Notifs.history.slice(0, 40).map(i => i.kind + " | " + i.appName + " | " + i.summary).join("\n")
        summarizer.command = ["sh", "-c", 'printf "%s\\n" "$1" | sh -c "$2" | head -1', "sh", text, opts.summaryCommand]
        summarizer.running = true
    }
    Process {
        id: summarizer
        stdout: StdioCollector { onStreamFinished: root.modelSummary = text.trim() }
    }
    Connections { target: Notifs; function onHistoryChanged() { root.modelSummary = "" } }

    Frame { anchors.fill: parent; accent: Theme.you }

    Column {
        id: head
        x: 26; y: 22
        width: parent.width - 52
        spacing: 14
        PanelTitle { width: parent.width; glyph: "鴉"; text: "Notifications"; note: root.summary === "Nothing waiting." ? "" : Notifs.history.length + (Notifs.history.length === 1 ? " message" : " messages") }
        Row {
            spacing: 14
            Segmented { visible: root.tabs.length > 1; choices: root.tabs; current: root.tab; onPicked: v => root.tab = v }
        }
        Label { width: parent.width; wrapMode: Text.Wrap; text: root.tab === "Ledger" ? root.summary : "Today, as it happened."; color: Theme.muted }
    }

    Column {   // nobody wrote: say so with some grace
        visible: root.tab === "Ledger" && Notifs.history.length === 0
        anchors.centerIn: parent
        spacing: 6
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "静"; font.family: Theme.fontKanji; font.pixelSize: 120; color: Theme.paper; opacity: 0.12 }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No ravens. The realm is quiet."; color: Theme.muted }
    }

    Flickable {
        id: body
        anchors { top: head.bottom; topMargin: 14; left: parent.left; leftMargin: 26; right: parent.right; rightMargin: 26; bottom: foot.top; bottomMargin: 10 }
        contentHeight: root.tab === "Ledger" ? ledgerCol.implicitHeight : logCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: ledgerCol
            visible: root.tab === "Ledger"
            width: body.width
            spacing: 14
            Repeater {
                model: [{ name: "People", groups: root.ledger.people, muted: false }, { name: "Crew", groups: root.ledger.crew, muted: false }, { name: "Realm", groups: root.ledger.realm, muted: true }]
                Column {
                    id: section
                    required property var modelData
                    width: ledgerCol.width
                    spacing: 4
                    visible: modelData.groups.length > 0
                    Label { title: true; text: section.modelData.name + (section.modelData.muted ? "  · muted" : ""); font.pixelSize: 17; weight: 600; color: section.modelData.name === "Crew" ? Theme.agent : Theme.paper }
                    Repeater {
                        model: section.modelData.groups
                        Item {
                            id: grp
                            required property var modelData
                            width: section.width
                            height: 28 + (section.modelData.muted ? 0 : Math.min(3, modelData.items.length) * 23)
                            Label { text: grp.modelData.name + "  ×" + grp.modelData.count; font.pixelSize: 17; color: Theme.paper }
                            Column {
                                y: 26; x: 10
                                visible: !section.modelData.muted
                                Repeater {
                                    model: grp.modelData.items.slice(0, 3)
                                    Label {
                                        id: line
                                        required property var modelData
                                        width: grp.width - 10; elide: Text.ElideRight; text: modelData.summary
                                        color: lineOver.containsMouse ? Theme.paper : Theme.muted
                                        MouseArea { id: lineOver; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.leave(); Notifs.open(line.modelData.id, 0) } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            id: logCol
            visible: root.tab === "Flight Log"
            width: body.width
            spacing: 6
            Repeater {
                model: root.timeline
                Row {
                    id: ev
                    required property var modelData
                    spacing: 10
                    Label { width: 50; text: Qt.formatTime(new Date(ev.modelData.t), "HH:mm"); font.pixelSize: 15; color: Theme.muted }
                    Text { width: 24; text: root.glyphs[ev.modelData.kind] || "·"; font.family: Theme.fontKanji; font.pixelSize: 14; color: ev.modelData.kind === "agent" ? Theme.agent : ev.modelData.kind === "journal" ? Theme.you : Theme.paper }
                    Label { width: logCol.width - 94; wrapMode: Text.Wrap; text: ev.modelData.text; color: Theme.paper }
                }
            }
        }
    }

    Item {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 26 }
        height: 38
        Row {
            visible: root.tab === "Ledger"
            spacing: 8
            Chip { text: "Clear"; onClicked: Notifs.clearAll() }
            Chip { text: Notifs.dnd ? "Do not disturb: on" : "Do not disturb: off"; active: Notifs.dnd; onClicked: Notifs.dnd = !Notifs.dnd }
        }
        Plate {
            visible: root.tab === "Flight Log" && root.opts.journalPrompt !== false
            anchors.fill: parent
            color: Qt.alpha(Theme.paper, 0.09)
            border.color: journal.activeFocus ? Theme.you : Qt.alpha(Theme.paper, 0.2)
            TextInput {
                id: journal
                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.fontRead; font.pixelSize: 16; font.variableAxes: ({ "wght": 500 }); color: Theme.paper
                onAccepted: { if (text.trim()) FlightLog.journal(text.trim()); text = "" }
                Text { visible: !journal.text && !journal.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: "One line for tonight…"; font: journal.font; color: Theme.muted }
            }
        }
    }
}
