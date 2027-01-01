import QtQuick
import qs.core

// A clickable area, also reachable with Tab and pressed with Enter or Space.
MouseArea {
    id: press

    property string label: ""
    readonly property bool lit: containsMouse || activeFocus
    signal picked()

    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: picked()
    onClicked: picked()
    Keys.onReturnPressed: picked()
    Keys.onSpacePressed: picked()
    Rectangle { anchors { fill: parent; margins: -4 } radius: 6; color: "transparent"; border { width: 2; color: Theme.over } visible: press.activeFocus }
}
