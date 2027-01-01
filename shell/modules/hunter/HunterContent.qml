pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import qs.core
import qs.services.hunter
import "../../services/hunter/hunter.js" as H

// Hunter System on the HUD (spec 5.9): level, rank, XP and today's quests, in the System's blue. Everything shown is the
// server's; Done only reports a quest, and Hunter pays XP when its owner confirms it there.
Item {
    id: root

    readonly property string moduleId: "hunter"
    readonly property var v: Hunter.view
    readonly property string note: Hunter.note || v.silent
    property bool leaving: false         // Disconnect was pressed once

    implicitHeight: body.implicitHeight + 48

    Connections {   // typed but not accepted: give it back
        target: Hunter
        function onRefused(args) {
            if (args[0] === "add") quest.back(args[1])
            else if (args[0] === "spend") money.back(args[1])
        }
    }

    component Line: Plate {
        id: line
        property string hint: ""
        signal typed(string text)
        function back(text) { if (!input.text) input.text = text }
        width: body.width
        height: 40
        border { width: 1; color: input.activeFocus ? Theme.agent : Qt.alpha(Theme.paper, 0.14) }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            maximumLength: 500
            font { family: Theme.fontRead; pixelSize: 16; variableAxes: ({ "wght": 500 }) }
            color: Theme.paper; selectionColor: Theme.agent; selectedTextColor: Theme.abyss
            Accessible.name: line.hint
            onAccepted: if (text.trim()) { line.typed(text.trim()); text = "" }
            Label { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; text: line.hint; color: Theme.muted }
        }
    }

    Frame { anchors.fill: parent; accent: Theme.agent }

    Flickable {
        anchors { fill: parent; leftMargin: 26; rightMargin: 26; topMargin: 22; bottomMargin: 20 }
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            width: parent.width
            spacing: 14

            PanelTitle { width: parent.width; glyph: "狩"; text: "THE SYSTEM"; accent: Theme.agent; note: root.v.asOf }
            Row {
                spacing: 26
                leftPadding: 12
                Item {   // rank crest
                    width: 66; height: 84
                    RectangularShadow { anchors.centerIn: parent; width: 50; height: 50; rotation: 45; blur: 22; color: Qt.alpha(Theme.agent, 0.5) }
                    Rectangle { anchors.centerIn: parent; width: 54; height: 54; rotation: 45; color: Theme.abyss; border.color: Theme.agent; border.width: 2 }
                    Label { title: true; anchors.centerIn: parent; text: root.v.rank || "?"; font.pixelSize: 30; weight: 700; color: Theme.agent }
                }
                Column {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter
                    Label { title: true; text: root.v.offline ? "Unawakened" : "Level " + root.v.level; font.pixelSize: 30 }
                    Rectangle {   // XP inside this level
                        visible: root.v.xpNeeded > 0
                        width: body.width - 116; height: 5; radius: 2.5
                        color: Qt.alpha(Theme.paper, 0.14)
                        Rectangle { width: parent.width * Math.min(1, root.v.xp / Math.max(1, root.v.xpNeeded)); height: 5; radius: 2.5; color: Theme.agent }
                    }
                    Label { visible: !root.v.offline; text: root.v.xp + " of " + root.v.xpNeeded + " XP, " + root.v.gold + " gold"; font.pixelSize: 15; color: Theme.muted }
                    Label { visible: root.v.streak > 0; text: root.v.streak + (root.v.streak === 1 ? " day" : " days") + " in a row" + (root.v.streakEnds ? ", ends today" : ""); font.pixelSize: 15; color: root.v.streakEnds ? Theme.amber : Theme.muted }
                }
            }
            Label {
                visible: !root.v.connected
                width: parent.width; wrapMode: Text.Wrap
                text: "Hunter isn't connected. Make a reading and a writing key in the app, under Settings, Connected apps. Then press Connect and open this panel again."
                color: Theme.muted
            }
            Label { visible: root.note !== ""; width: parent.width; wrapMode: Text.Wrap; text: root.note; color: Theme.amber }

            Rectangle { visible: !root.v.stale; width: parent.width; height: 1; color: Theme.line }
            Label { title: true; visible: !root.v.stale; text: "TODAY'S QUESTS, " + root.v.left + " LEFT"; font.pixelSize: 13; font.letterSpacing: 2 }
            Label { visible: !root.v.stale && root.v.list.length === 0; text: root.v.done > 0 ? "All done for today." : "Nothing planned for today."; color: Theme.muted }
            Repeater {
                model: root.v.list
                Item {
                    id: q
                    required property var modelData
                    readonly property bool open: modelData.state === "open"
                    width: body.width
                    height: 44
                    Label { id: what; width: parent.width - (q.open && root.v.canQuest ? 90 : 0); elide: Text.ElideRight; text: (q.modelData.important ? "★ " : "") + q.modelData.title; opacity: q.open ? 1 : 0.65 }
                    Label {
                        y: 22; font.pixelSize: 14
                        text: q.modelData.state === "waiting" ? "Waiting for your OK in the app" : q.modelData.state === "unsent" ? "Waiting for your OK, not sent yet"
                            : [q.modelData.difficulty, q.modelData.xp + " XP", q.modelData.late ? "overdue" : q.modelData.time].filter(t => t).join(", ")
                        color: !q.open ? Theme.agent : q.modelData.late ? Theme.amber : Theme.muted
                    }
                    Chip { visible: q.open && root.v.canQuest; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Done"; accent: Theme.agent; onClicked: Hunter.reportDone(q.modelData.id) }
                }
            }
            Label { visible: root.v.hidden > 0; text: "And " + root.v.hidden + " more in the app"; color: Theme.muted }
            Line { id: quest; visible: root.v.canQuest; hint: "Add a quest for today"; onTyped: text => Hunter.addQuest(text) }

            Column {
                visible: root.v.money !== null
                spacing: 4
                readonly property var m: root.v.money || { spent_today: 0, spent_month: 0, budget_left: null, owed_to_you: 0 }
                Label { text: H.rupees(parent.m.spent_today) + " spent today, " + H.rupees(parent.m.spent_month) + " this month" }
                Label {
                    font.pixelSize: 15; color: parent.m.budget_left !== null && parent.m.budget_left < 0 ? Theme.amber : Theme.muted
                    text: [parent.m.budget_left === null ? "" : parent.m.budget_left < 0 ? H.rupees(-parent.m.budget_left) + " over budget" : H.rupees(parent.m.budget_left) + " left",
                           parent.m.owed_to_you > 0 ? H.rupees(parent.m.owed_to_you) + " owed to you" : "", root.v.moneyAsOf].filter(t => t).join(", ")
                    visible: text !== ""
                }
            }
            Line { id: money; visible: root.v.canMoney; hint: "Add an expense, like 45.50 Tea"; onTyped: text => Hunter.addExpense(text) }
            Label { visible: root.v.workouts !== null; text: root.v.workouts ? root.v.workouts.this_week + (root.v.workouts.this_week === 1 ? " workout" : " workouts") + " this week" : ""; font.pixelSize: 15; color: Theme.muted }

            Repeater {   // typed work that is not in Hunter yet
                model: root.v.queue
                Item {
                    id: e
                    required property var modelData
                    readonly property bool stuck: modelData.state !== "waiting"
                    width: body.width
                    height: 44
                    Label { width: parent.width - (e.stuck ? 160 : 0); elide: Text.ElideRight; text: e.modelData.text; opacity: 0.8 }
                    Label { y: 22; width: parent.width - (e.stuck ? 160 : 0); elide: Text.ElideRight; font.pixelSize: 14; color: e.stuck ? Theme.amber : Theme.muted
                        text: e.modelData.state === "aside" ? e.modelData.why : e.modelData.state === "old" ? "Over a week old. Still send it?" : "Waiting to be sent" }
                    Row {
                        visible: e.stuck
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Chip { text: "Send"; accent: Theme.agent; onClicked: Hunter.sendAgain(e.modelData.n) }
                        Chip { text: "Drop"; onClicked: Hunter.drop(e.modelData.n) }
                    }
                }
            }
            Row {
                spacing: 8
                Chip { text: root.v.connected ? "New keys" : "Connect"; accent: Theme.agent; onClicked: Quickshell.execDetached(Hunter.connectInTerminal()) }
                Chip {
                    visible: root.v.connected
                    text: root.leaving ? "Sure?" : "Disconnect"
                    active: root.leaving
                    onClicked: { if (root.leaving) Hunter.disconnect(true); root.leaving = !root.leaving }
                }
                Label { visible: root.leaving && root.v.queue.length > 0; anchors.verticalCenter: parent.verticalCenter; text: "Unsent work is lost"; color: Theme.amber }
            }
        }
    }
}
