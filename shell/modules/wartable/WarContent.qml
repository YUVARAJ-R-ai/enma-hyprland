pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services.hypr
import qs.services.orca
import "../../services/kanji/kanji.js" as K
import "war.js" as W

// War Table (spec 5.6): workspaces as territories on a tilted map table, each with its banner.
// Agent territories glow blue. Real perspective from a projected rotation; only rotation, scale
// and opacity move. Lives only while the overview is open.
Item {
    id: root

    readonly property string moduleId: "wartable"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    property real tilt: 38
    property var workspaces: Hypr.workspaces.map(w => ({ id: w.id, windows: w.toplevels.values.map(t => ({ cls: (t.lastIpcObject && t.lastIpcObject.class) || "", title: t.title, handle: t.wayland, address: t.address })) }))
    readonly property var lands: W.territories(workspaces, Orca.counts)
    readonly property var dims: W.grid(lands.length)
    // What the table shows: also the named workspaces nobody has entered yet.
    readonly property var tiles: K.slots(kanji.length, lands.map(l => l.id)).map(id => lands.find(l => l.id === id) || { id: id, windows: [], agent: false })
    readonly property var tileDims: W.grid(tiles.length)
    readonly property var kanji: { const b = Settings.module("bar"); return b && Array.isArray(b.options.kanji) ? b.options.kanji : K.DEFAULT }
    signal chosen(int id)
    property bool dryRun: false
    signal sent(string cmd)

    // Dragging a window to another desktop. `carried` is the window under the pointer, `over` the desktop it would land on.
    property var carried: null
    property int from: 0
    property int over: 0
    function send(cmd) { sent(cmd); if (!dryRun) Hypr.dispatch(cmd) }
    function deskAt(x, y) {
        for (let i = 0; i < plates.count; i++) {
            const p = plates.itemAt(i), at = p && p.mapFromItem(root, x, y)
            if (at && at.x >= 0 && at.y >= 0 && at.x < p.width && at.y < p.height) return p.modelData.id
        }
        return 0
    }
    function carry(w, id, x, y) { carried = w; from = id; ghost.x = x - ghost.width / 2; ghost.y = y - ghost.height / 2; over = deskAt(x, y) }
    function drop() {
        if (carried && over && over !== from) send("movetoworkspacesilent " + over + ",address:0x" + String(carried.address).replace(/^0x/, ""))
        carried = null
        over = 0
    }
    function visit(w) { send("focuswindow address:0x" + String(w.address).replace(/^0x/, "")); dismissed() }

    function choose(id) { Hypr.dispatch("workspace " + id); chosen(id) }
    function play() { enter.restart() }

    signal dismissed()
    Rectangle { anchors.fill: parent; color: Theme.ink }
    Image { anchors.fill: parent; source: Theme.glass; fillMode: Image.PreserveAspectCrop; opacity: 0.45; asynchronous: true }
    MouseArea { anchors.fill: parent; onClicked: root.dismissed() }   // a click beside the table closes it
    Column {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 34 }
        spacing: 4
        Label { title: true; anchors.horizontalCenter: parent.horizontalCenter; text: "Desktops"; font.pixelSize: 40; weight: 600; color: Theme.paper }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: root.carried ? (root.over && root.over !== root.from ? "Let go to move it here" : "Drop it on another desktop") : "Pick one, press its number, or drag a window to another desktop"; color: Theme.muted }
    }

    Item {
        id: table
        width: Math.min(parent.width - 420, 1180)
        height: Math.min(parent.height - 300, 760)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 40
        transform: Rotation { id: rot; origin.x: table.width / 2; origin.y: table.height / 2; axis { x: 1; y: 0; z: 0 } angle: root.tilt }

        Frame { anchors { fill: parent; margins: -26 } accent: Theme.you }   // the table
        Grid {
            id: grid
            anchors.fill: parent
            columns: root.tileDims.cols
            spacing: 18
            Repeater {
                id: plates
                model: root.tiles
                Plate {
                    id: land
                    required property var modelData
                    readonly property bool target: root.carried !== null && root.over === modelData.id && root.from !== modelData.id
                    readonly property bool focused: Hypr.focusedWorkspaceId === modelData.id
                    width: (grid.width - (root.tileDims.cols - 1) * 18) / root.tileDims.cols
                    height: (grid.height - (root.tileDims.rows - 1) * 18) / root.tileDims.rows
                    color: land.modelData.agent ? Theme.abyss : Qt.tint(Theme.panel, focused ? Qt.alpha(Theme.you, 0.22) : Qt.alpha(Theme.paper, land.target ? 0.24 : hov.containsMouse ? 0.14 : 0.07))
                    border.color: modelData.agent ? Theme.agent : focused || target ? Theme.you : Qt.alpha(Theme.paper, 0.18)
                    border.width: target ? 4 : modelData.agent || focused ? 2 : 1
                    RectangularShadow { z: -1; visible: land.modelData.agent || land.focused; anchors.fill: parent; blur: 34; color: Qt.alpha(land.modelData.agent ? Theme.agent : Theme.you, 0.5) }
                    MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.choose(land.modelData.id) }
                    Text { x: 18; y: 8; text: K.glyph(land.modelData.id, root.kanji); font.family: Theme.fontKanji; font.weight: Font.Bold; font.pixelSize: 54; opacity: land.modelData.windows.length || land.focused ? 1 : 0.5; color: land.focused ? Theme.you : Theme.paper }
                    Label { x: 90; y: 36; text: land.modelData.id + (land.focused ? ", you are here" : land.modelData.windows.length ? ", " + land.modelData.windows.length + (land.modelData.windows.length === 1 ? " window" : " windows") : ", empty"); font.pixelSize: 19; color: Theme.muted }
                    Flow {
                        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; margins: 18; topMargin: 88 }
                        spacing: 8
                        clip: true
                        Repeater {
                            model: land.modelData.windows
                            Item {
                                id: win
                                required property var modelData
                                width: 200; height: 128
                                opacity: root.carried && root.carried.address === modelData.address ? 0.35 : 1
                                Plate { anchors.fill: parent; color: Theme.panel; border.color: Theme.line }
                                ScreencopyView {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    visible: root.opts.thumbnails !== false && hasContent
                                    captureSource: root.opts.thumbnails !== false && root.visible ? win.modelData.handle || null : null
                                    live: false
                                    constraintSize: Qt.size(400, 256)
                                }
                                Label { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 } elide: Text.ElideRight; text: win.modelData.title || win.modelData.cls; font.pixelSize: 14; color: Theme.paper }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: root.carried ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    property point start
                                    onPressed: m => start = Qt.point(m.x, m.y)
                                    onPositionChanged: m => {
                                        if (!pressed || (!root.carried && Math.hypot(m.x - start.x, m.y - start.y) < 10)) return
                                        const at = mapToItem(root, m.x, m.y)
                                        root.carry(win.modelData, land.modelData.id, at.x, at.y)
                                    }
                                    onReleased: if (root.carried) root.drop(); else root.visit(win.modelData)
                                    onCanceled: { root.carried = null; root.over = 0 }
                                    Accessible.role: Accessible.Button
                                    Accessible.name: "Go to " + (win.modelData.title || win.modelData.cls) + ", or drag it to another desktop"
                                }
                            }
                        }
                    }
                }
            }
        }
        Label { visible: root.tiles.length === 0; anchors.centerIn: parent; text: "No territories yet."; font.pixelSize: 17; color: Theme.muted }
    }

    Plate {   // the window in the hand
        id: ghost
        visible: root.carried !== null
        width: 220; height: 140
        rotation: -3
        color: Theme.panel
        border { color: Theme.you; width: 2 }
        RectangularShadow { z: -1; anchors.fill: parent; blur: 30; offset.y: 12; color: Qt.alpha(Theme.shade, 0.6) }
        ScreencopyView { anchors { fill: parent; margins: 2 } captureSource: root.carried ? root.carried.handle || null : null; live: false; constraintSize: Qt.size(440, 280) }
        Label { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6 } elide: Text.ElideRight; text: root.carried ? root.carried.title || root.carried.cls : ""; font.pixelSize: 14; color: Theme.paper }
    }

    ParallelAnimation {
        id: enter
        NumberAnimation { target: rot; property: "angle"; from: root.tilt > 0 ? root.tilt + 22 : 0; to: root.tilt; duration: Theme.motion.unfurl; easing.type: Easing.OutCubic }
        NumberAnimation { target: table; property: "scale"; from: 0.94; to: 1; duration: Theme.motion.unfurl; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: Theme.motion.fade }
    }
}
