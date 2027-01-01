pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// The small centred prompt (variant "prompt"); the engine does the finding and running.
Engine {
    id: root

    implicitHeight: 104 + Math.max(1, rows.length) * 58 + 16
    onFilled: { field.cursorPosition = field.text.length; field.forceActiveFocus() }
    function focusField() { field.forceActiveFocus() }

    Frame { anchors.fill: parent; accent: Theme.you }

    Plate {
        id: box
        x: 24; y: 26
        width: parent.width - 48
        height: 56
        border.color: Theme.you
        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "命"; font.family: Theme.fontKanji; font.weight: Font.Bold; font.pixelSize: 26; color: Theme.you }
        TextInput {
            id: field
            anchors { left: parent.left; leftMargin: 60; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: root.query
            onTextEdited: root.query = text
            focus: true
            clip: true
            font.family: Theme.fontRead
            font.pixelSize: 21
            font.variableAxes: ({ "wght": 500 })
            color: Theme.paper
            selectionColor: Theme.hot
            selectedTextColor: Theme.hotFg
            Keys.onDownPressed: root.selected = Math.min(root.rows.length - 1, root.selected + 1)
            Keys.onUpPressed: root.selected = Math.max(0, root.selected - 1)
            Keys.onReturnPressed: root.execute(root.rows[root.selected])
            Keys.onTabPressed: root.selected = (root.selected + 1) % Math.max(1, root.rows.length)
            Label { visible: !field.text; anchors.verticalCenter: parent.verticalCenter; text: "What is your command?"; font.pixelSize: 21; color: Theme.muted }
        }
    }

    Column {
        anchors { top: box.bottom; topMargin: 14; left: box.left; right: box.right }
        spacing: 2
        Label { visible: root.query !== "" && root.results.length === 0; x: 66; height: 50; verticalAlignment: Text.AlignVCenter; text: "Nothing by that name."; font.pixelSize: 18; color: Theme.muted }
        Repeater {
            model: root.rows
            ResultRow { width: box.width; on: index === root.selected; onHovered: (x, y) => root.point(x, y, index); onPicked: root.execute(modelData) }
        }
    }
}
