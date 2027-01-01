pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// A small line, a question and its answers. Used by agents and by today's quest.
Column {
    id: ask

    property string from: ""
    property string title: ""
    property string note: ""
    property var answers: []             // [{ id, text }]; the first is the main one, `quiet` ones sit at the right
    property bool agent: false           // agents always carry the same small mark
    property bool writing: false         // a line for own words
    signal answered(string id)
    signal wrote(string text)

    function focusLine() { line.text = ""; line.forceActiveFocus() }

    Row {
        spacing: 9
        Rectangle { visible: ask.agent; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; rotation: 45; color: Theme.agent }
        Words { text: ask.from; font.pixelSize: 16; opacity: .85 }
    }
    Item { width: 1; height: 5 }
    Words {
        width: ask.width; wrapMode: Text.Wrap; maximumLineCount: 6; elide: Text.ElideRight
        text: ask.title
        font.family: Theme.fontTitle; font.pixelSize: 26; heavy: 600; lineHeight: 1.12
    }
    Words { visible: ask.note !== ""; width: ask.width; topPadding: 6; wrapMode: Text.Wrap; text: ask.note; font.pixelSize: 15; opacity: .8 }
    Item { width: 1; height: 20 }
    Item {
        width: ask.width; height: 41
        Row {
            spacing: 10
            Repeater { model: ask.answers.filter(a => !a.quiet); Btn { required property var modelData; required property int index; size: 16; main: index === 0 && !ask.writing; text: modelData.text; onClicked: ask.answered(modelData.id) } }
        }
        Row {
            anchors.right: parent.right
            Repeater { model: ask.answers.filter(a => a.quiet); Btn { required property var modelData; quiet: true; height: 41; text: modelData.text; onClicked: ask.answered(modelData.id) } }
        }
    }
    Item { visible: ask.writing; width: 1; height: 12 }
    Rectangle {
        visible: ask.writing
        width: ask.width; height: 46
        radius: Math.min(16, Theme.radius)
        color: Qt.alpha(Theme.paper, .09)
        TextInput {
            id: line
            anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            maximumLength: 300
            renderType: TextInput.NativeRendering
            font { family: Theme.fontRead; pixelSize: 17; weight: 500; variableAxes: ({ wght: 500 }) }
            color: Theme.paper; selectionColor: Theme.hot; selectedTextColor: Theme.hotFg
            onAccepted: if (text.trim()) ask.wrote(text)
            Words { visible: !line.text; anchors.verticalCenter: parent.verticalCenter; text: "Or in your own words, then Enter"; font.pixelSize: 17; opacity: .72 }
        }
    }
}
