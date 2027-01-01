pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core

// The one hidden drawer for apps that insist on a tray icon (spec 5.5). Left click activates,
// right click opens the app's menu.
Item {
    id: root

    readonly property string moduleId: "tray"
    property var window: null
    readonly property var items: SystemTray.items.values

    Frame { anchors.fill: parent; accent: Theme.you }
    PanelTitle { x: 22; y: 18; width: parent.width - 44; glyph: "箱"; text: "Tray" }
    Label { visible: root.items.length === 0; x: 22; y: 74; text: "No app put an icon in the tray."; color: Theme.muted }
    Flow {
        x: 22; y: 74
        width: parent.width - 44
        spacing: 16
        Repeater {
            model: root.items
            Item {
                id: it
                required property var modelData
                width: 36; height: 36
                IconImage { anchors.fill: parent; source: it.modelData.icon }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton && it.modelData.hasMenu && root.window) {
                            const p = it.mapToItem(null, 0, it.height)
                            it.modelData.display(root.window, p.x, p.y)
                        } else it.modelData.activate()
                    }
                }
            }
        }
    }
}
