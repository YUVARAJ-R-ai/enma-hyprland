import QtQuick
import ".."

// On/off pill, in the owner's colour when on: the owner is the one choosing.
Item {
    id: tg
    property bool checked: false
    signal toggled(bool value)

    width: 48
    height: 26

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: tg.checked ? Theme.you : Qt.alpha(Theme.paper, 0.14)
        border.color: tg.checked ? Theme.you : Qt.alpha(Theme.paper, 0.30)
    }
    Rectangle {
        width: 18; height: 18; radius: 9
        y: 4
        x: tg.checked ? tg.width - 22 : 4
        color: tg.checked ? Theme.ink : Theme.paper
        Behavior on x { NumberAnimation { duration: Theme.motion.fade } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.toggled(!tg.checked) }
}
