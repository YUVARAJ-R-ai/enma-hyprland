import QtQuick
import ".."

// Panel heading: kanji, title in the world's title face, and a hairline that fades out. `note` sits at the right.
Item {
    id: h

    property string glyph: ""
    property string text: ""
    property string note: ""
    property color accent: Theme.you

    implicitWidth: 300
    implicitHeight: 44

    Row {
        spacing: 12
        height: 34
        Text { visible: h.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; text: h.glyph; font.family: Theme.fontKanji; font.pixelSize: 25; font.weight: Font.Bold; color: h.accent }
        Label { title: true; anchors.verticalCenter: parent.verticalCenter; text: h.text; font.pixelSize: 24; weight: 600; color: Theme.paper }
    }
    Label { anchors { right: parent.right; rightMargin: 14; baseline: parent.top; baselineOffset: 25 } text: h.note; color: Theme.muted }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: h.accent }
            GradientStop { position: 0.55; color: Theme.line }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
