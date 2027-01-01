import QtQuick
import qs.core

// A button in the current world's corners. main = the filled one, quiet = words only.
Rectangle {
    id: b

    property string text: ""
    property bool main: false
    property bool quiet: false
    property bool dot: false              // an open window
    property string icon: ""             // a line drawing before the words
    readonly property int lead: (dot ? 14 : 0) + (icon ? 27 : 0)
    property int size: 16
    property int maxWidth: 500
    readonly property color ink: main ? Theme.hotFg : Theme.paper
    signal clicked()

    implicitWidth: Math.min(maxWidth, lbl.implicitWidth + lead + (quiet ? 12 : 34))
    implicitHeight: quiet ? 34 : size + 25
    topLeftRadius: Math.min(height / 2, Theme.corners[0] * .6)
    topRightRadius: Math.min(height / 2, Theme.corners[1] * .6)
    bottomRightRadius: Math.min(height / 2, Theme.corners[2] * .6)
    bottomLeftRadius: Math.min(height / 2, Theme.corners[3] * .6)
    color: main ? Theme.hot : quiet && !area.containsMouse ? "transparent" : Qt.alpha(Theme.paper, area.containsMouse ? .17 : .09)
    transform: Translate { y: area.containsMouse && !b.quiet && !area.pressed ? -2 : 0; Behavior on y { NumberAnimation { duration: Theme.motion.snap; easing.type: Easing.OutExpo } } }
    scale: area.pressed ? .97 : 1
    Accessible.role: Accessible.Button
    Accessible.name: text

    Row {
        anchors.centerIn: parent
        spacing: 8
        Rectangle { visible: b.dot; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: b.ink; opacity: .8 }
        LineIcon { visible: b.icon !== ""; anchors.verticalCenter: parent.verticalCenter; size: 19; path: b.icon; color: b.ink }
        Words {
            id: lbl
            width: Math.min(implicitWidth, b.width - b.lead - (b.quiet ? 8 : b.icon ? 18 : 28))
            elide: Text.ElideRight
            text: b.text
            font.pixelSize: b.size; heavy: b.quiet ? 500 : 600
            color: b.ink
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
