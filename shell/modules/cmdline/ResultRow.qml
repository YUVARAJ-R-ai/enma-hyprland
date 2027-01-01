import QtQuick
import qs.core

// One hit: icon, name, what it is. Shared by the prompt and the drawer.
Plate {
    id: row

    required property var modelData
    required property int index
    property bool on: false
    readonly property color tone: modelData.kind === "agent" ? Theme.agent : Theme.you
    readonly property string icon: modelData.kind === "app" ? modelData.icon : ""
    readonly property bool line: modelData.kind !== "app" && !!modelData.icon
    signal hovered(real x, real y)       // in the window
    signal picked()
    signal menu(real x, real y)

    height: 56
    color: on ? Qt.alpha(tone, 0.22) : "transparent"
    border.color: on ? Qt.alpha(tone, 0.6) : "transparent"

    AppIcon { visible: row.icon !== ""; x: 14; anchors.verticalCenter: parent.verticalCenter; implicitSize: 36; source: row.icon }
    LineIcon { visible: row.line; x: 18; anchors.verticalCenter: parent.verticalCenter; size: 28; path: row.line ? row.modelData.icon : ""; color: row.on ? row.tone : Theme.paper }
    Text {
        visible: row.icon === "" && !row.line
        x: 14; width: 36; anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        text: row.modelData.glyph || ({ app: "開", agent: "◆", setting: "構", power: "門", file: "探", clip: "写", shot: "影", phone: "話", url: "開", world: "界", window: "窓" })[row.modelData.kind] || "·"
        font.family: Theme.fontKanji; font.pixelSize: 23; color: row.on ? row.tone : Theme.muted
    }
    Label { x: 66; y: 6; width: parent.width - 80; elide: Text.ElideRight; text: row.modelData.label; font.pixelSize: 18; weight: 600; color: row.modelData.kind === "agent" ? Theme.agent : Theme.paper }
    Label { x: 66; y: 30; width: parent.width - 80; elide: Text.ElideRight; text: row.modelData.sub || (row.modelData.kind === "app" ? "App" : "OS Rise"); font.pixelSize: 15; color: Theme.muted }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: mouse => { const p = mapToItem(null, mouse.x, mouse.y); row.hovered(p.x, p.y) }
        onPressAndHold: mouse => row.menu(mouse.x, mouse.y)
        onClicked: mouse => mouse.button === Qt.RightButton ? row.menu(mouse.x, mouse.y) : row.picked()
    }
}
