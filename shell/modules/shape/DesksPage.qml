pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.core
import qs.services.hypr
import "icons.js" as I
import "shape.js" as S

// The desktops with their windows where they really are: click to go there, drag a window to move it. Below, the owner's apps.
Item {
    id: page
    required property var menu           // the MenuView: naming its type here would be a circle
    readonly property int count: Math.max(5, Math.min(10, menu.opts.desks || 10))
    readonly property var windows: S.windows(Hyprland.toplevels.values.map(t => ({ address: t.address, title: t.title, handle: t.wayland, ipc: t.lastIpcObject })), Screen.width, Screen.height)
    readonly property real cw: (width - 4 * 8) / 5
    readonly property real ch: 103
    property var carried: null
    property int over: 0
    property point hand
    function deskAt(x, y) {
        const c = Math.floor(x / (cw + 8)), r = Math.floor(y / (ch + 8)), id = r * 5 + c + 1
        return x >= 0 && y >= 0 && c < 5 && id <= count ? id : 0
    }
    function drop() {
        const w = carried, to = over
        carried = null; over = 0
        if (w && to && to !== w.desk) { menu.send("movetoworkspacesilent " + to + ",address:0x" + w.address); Hyprland.refreshToplevels() }
    }

    Repeater {
        model: page.count
        Rectangle {
            id: desk
            required property int index
            readonly property int id: index + 1
            readonly property bool here: Hypr.focusedWorkspaceId === id
            readonly property bool target: page.carried !== null && page.over === id && page.carried.desk !== id
            x: index % 5 * (page.cw + 8); y: Math.floor(index / 5) * (page.ch + 8)
            width: page.cw; height: page.ch
            radius: Math.min(12, Theme.radius)
            color: Qt.alpha(Theme.paper, target ? .24 : area.containsMouse ? .12 : .065)
            border { width: here || target ? 2 : 0; color: Theme.hot }
            Accessible.role: Accessible.Button
            Accessible.name: "Desktop " + id
            Words { anchors.centerIn: parent; text: desk.id; font.pixelSize: 30; heavy: 600; opacity: desk.here ? .8 : .35 }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.menu.act({ kind: "desk", id: desk.id, label: "Desktop " + desk.id }) }
        }
    }
    Repeater {
        model: page.windows.filter(w => w.desk <= page.count)
        Rectangle {
            id: win
            required property var modelData
            readonly property bool held: page.carried !== null && page.carried.address === modelData.address
            readonly property real dx: (modelData.desk - 1) % 5 * (page.cw + 8) + 3
            readonly property real dy: Math.floor((modelData.desk - 1) / 5) * (page.ch + 8) + 3
            readonly property var icon: page.menu.iconOf(modelData.cls)
            x: held ? page.hand.x - width / 2 : dx + modelData.x * (page.cw - 6)
            y: held ? page.hand.y - height / 2 : dy + modelData.y * (page.ch - 6)
            z: held ? 10 : modelData.floating ? 2 : 1
            width: Math.max(26, modelData.w * (page.cw - 6)); height: Math.max(22, modelData.h * (page.ch - 6))
            radius: 5
            clip: true
            color: Theme.panel
            border { width: 1; color: grip.containsMouse || held ? Theme.hot : Qt.alpha(Theme.paper, .25) }
            ScreencopyView {
                anchors { fill: parent; margins: 1 }
                captureSource: page.menu.active && page.visible && page.menu.opts.previews !== false ? win.modelData.handle || null : null
                live: false
                constraintSize: Qt.size(330, 206)
            }
            Rectangle { anchors.centerIn: parent; visible: win.icon !== ""; width: 34; height: 34; radius: 9; color: Qt.alpha(Theme.panel, .8); AppIcon { anchors.centerIn: parent; implicitSize: 26; source: win.icon } }
            Words { visible: win.icon === ""; anchors.centerIn: parent; text: (win.modelData.cls || "?").charAt(0).toUpperCase(); font.pixelSize: 18; heavy: 600 }
            MouseArea {
                id: grip
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: page.carried ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                property point start
                Accessible.role: Accessible.Button
                Accessible.name: "Go to " + win.modelData.title + ", or drag it to another desktop"
                onPressed: m => start = Qt.point(m.x, m.y)
                onPositionChanged: m => {
                    if (!pressed || (!page.carried && Math.hypot(m.x - start.x, m.y - start.y) < 6)) return
                    page.hand = mapToItem(page, m.x, m.y)
                    page.carried = win.modelData
                    page.over = page.deskAt(page.hand.x, page.hand.y)
                }
                onReleased: if (page.carried) page.drop(); else page.menu.act({ kind: "window", address: win.modelData.address, label: win.modelData.title })
                onCanceled: { page.carried = null; page.over = 0 }
            }
        }
    }
    Words {
        y: 2 * page.ch + 8 + 9
        width: parent.width; horizontalAlignment: Text.AlignHCenter
        text: page.carried ? (page.over && page.over !== page.carried.desk ? "Let go to move it to desktop " + page.over : "Drop it on another desktop") : "Click to go there. Drag a window to move it."
        font.pixelSize: 14; opacity: .75
    }

    Card {   // the owner's apps
        y: 254; width: parent.width; height: 142
        Row {
            anchors.centerIn: parent
            spacing: 6
            Repeater {
                model: page.menu.pinned
                Item {
                    id: pin
                    required property var modelData
                    width: 86; height: 104
                    readonly property string icon: page.menu.iconFor(modelData.entry.icon)
                    Rectangle {
                        id: plate
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 66; height: 66; radius: Math.min(18, Theme.radius)
                        color: Qt.alpha(Theme.paper, tap.containsMouse ? .2 : .1)
                        scale: tap.pressed ? .94 : 1
                        AppIcon { anchors.centerIn: parent; visible: pin.icon !== ""; implicitSize: 46; source: pin.icon }
                        Words { visible: pin.icon === ""; anchors.centerIn: parent; text: pin.modelData.label.charAt(0); font.pixelSize: 30; heavy: 600 }
                    }
                    Words { y: 74; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: pin.modelData.label; font.pixelSize: 14 }
                    MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: pin.modelData.label; onClicked: page.menu.act(pin.modelData) }
                    IconBtn {   // take it off the row
                        anchors { right: plate.right; top: plate.top; margins: -8 }
                        visible: tap.containsMouse || hov.hovered
                        size: 24; main: true; rotation: 45; icon: I.plus; name: "Take " + pin.modelData.label + " off this row"
                        onClicked: page.menu.pin(pin.modelData.entry.id)
                        HoverHandler { id: hov }
                    }
                }
            }
            Item {
                visible: page.menu.pinned.length < 9
                width: 86; height: 104
                IconBtn { anchors.horizontalCenter: parent.horizontalCenter; size: 66; icon: I.plus; name: "Add an app"; onClicked: page.menu.startPinning() }
                Words { y: 74; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Add"; font.pixelSize: 14; opacity: .8 }
            }
        }
    }
}
