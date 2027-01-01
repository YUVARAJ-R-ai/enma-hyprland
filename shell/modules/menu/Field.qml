import QtQuick
import qs.core

// A text field with a hint. `done` fires on Enter and when the field is left.
Rectangle {
    id: f
    property alias text: input.text
    property alias input: input
    property string hint: ""
    signal done(string text)

    height: 40
    radius: Math.min(Theme.radius, 12)
    color: Qt.alpha(Theme.ink, 0.7)
    border.color: input.activeFocus ? Theme.you : Theme.line
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: Theme.paper
        selectionColor: Theme.you
        font.family: Theme.fontData
        font.pixelSize: 15
        onEditingFinished: f.done(text)
        MenuText { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; width: parent.width; text: f.hint; font.pixelSize: 15; color: Theme.muted }
    }
}
