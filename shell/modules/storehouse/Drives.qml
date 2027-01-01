pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.storage
import "../../services/storage/storage.js" as S

// Every drive on the left; on the right what fills the chosen one, folder by folder.
Item {
    id: root

    property string device: ""
    property string folder: ""
    signal openFolder(string path)
    readonly property var drive: Storage.drives.find(d => d.dev === device) || null
    readonly property var view: folder ? S.look(Storage.trees, folder) : null
    readonly property bool busy: folder !== "" && S.under(folder, Storage.measuring || "\n")
    readonly property real hidden: view && drive && folder === drive.mount ? Math.max(0, drive.used - view.total) : 0

    function choose(d) { device = d.dev; go(d.state === "open" ? d.mount : "") }
    function go(path) { folder = path; list.contentY = 0; if (path) Storage.look(path) }
    // The fullest open drive is the one to look at first.
    function start() {
        if (drive || !Storage.drives.length) return
        const open = Storage.drives.filter(d => d.state === "open" && d.size > 5e9).sort((a, b) => b.used / b.size - a.used / a.size)
        if (open.length) choose(open[0])
    }
    Connections { target: Storage; function onDrivesChanged() { if (root.visible) root.start() } }

    Flickable {
        id: left
        width: 330
        height: parent.height
        contentHeight: drives.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: drives
            width: left.width
            spacing: 8
            Repeater {
                model: Storage.drives.slice().sort((a, b) => (a.state === "open" ? 0 : 1) - (b.state === "open" ? 0 : 1) || b.size - a.size)
                Plate {
                    id: d
                    required property var modelData
                    readonly property bool open: modelData.state === "open"
                    readonly property real part: modelData.size ? modelData.used / modelData.size : 0
                    width: drives.width
                    height: open ? 92 : 54
                    color: Qt.alpha(Theme.paper, modelData.dev === root.device ? 0.17 : over.containsMouse ? 0.12 : 0.06)
                    border.width: modelData.dev === root.device ? 2 : 0
                    border.color: Theme.you
                    Label { x: 16; y: d.open ? 11 : 7; text: d.modelData.name; font.pixelSize: d.open ? 19 : 16; weight: 600 }
                    Label { visible: d.open; anchors { right: parent.right; rightMargin: 16 } y: 13; text: Math.round(d.part * 100) + "%"; color: d.part >= Storage.critAt ? Theme.you : d.part >= Storage.warnAt ? Theme.amber : Theme.muted }
                    Rectangle {
                        visible: d.open
                        x: 16; y: 42; width: parent.width - 32; height: 8; radius: 4
                        color: Qt.alpha(Theme.paper, 0.14)
                        Rectangle { width: parent.width * d.part; height: parent.height; radius: 4; color: d.part >= Storage.critAt ? Theme.you : d.part >= Storage.warnAt ? Theme.amber : Theme.paper }
                    }
                    Label {
                        x: 16; y: d.open ? 59 : 28
                        width: parent.width - 32; elide: Text.ElideRight
                        font.pixelSize: 14; color: Theme.muted
                        text: d.open ? S.human(d.modelData.avail) + " free of " + S.human(d.modelData.size)
                            : d.modelData.state === "swap" ? S.human(d.modelData.used) + " used of " + S.human(d.modelData.size) + ", spare memory"
                            : S.human(d.modelData.size) + ", not opened in NixOS"
                    }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.choose(d.modelData) }
                }
            }
        }
    }

    Item {
        anchors { left: left.right; leftMargin: 28; right: parent.right; top: parent.top; bottom: parent.bottom }

        Column {   // a drive that isn't open: say what it is
            visible: root.drive !== null && !root.folder
            width: parent.width
            spacing: 8
            Label { title: true; text: root.drive ? root.drive.name : ""; font.pixelSize: 22 }
            Label {
                width: parent.width; wrapMode: Text.Wrap; color: Theme.muted
                text: !root.drive ? "" : S.human(root.drive.size) + " on " + root.drive.disk + " (" + root.drive.dev + "). "
                    + (root.drive.state === "swap" ? "The computer moves things here when memory is full." : "NixOS doesn't open it, so its contents can't be shown here.")
            }
        }

        Row {
            id: crumbs
            visible: root.folder !== ""
            spacing: 6
            height: 34
            Chip { visible: root.drive !== null && root.folder !== root.drive.mount; text: "Back"; onClicked: root.go(S.parent(root.folder)) }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 6
                width: Math.min(implicitWidth, 380); elide: Text.ElideLeft
                title: true; font.pixelSize: 19
                text: !root.drive ? "" : root.folder === root.drive.mount ? root.drive.name : root.drive.name + " / " + root.folder.slice(root.drive.mount === "/" ? 1 : root.drive.mount.length + 1).split("/").join(" / ")
            }
        }
        Row {
            visible: root.folder !== ""
            anchors.right: parent.right
            spacing: 8
            Chip { text: "Open in Files"; onClicked: root.openFolder(root.folder) }
            Chip { text: root.busy ? "Measuring…" : "Measure again"; onClicked: if (!root.busy) Storage.look(root.folder, true) }
        }
        Label {
            visible: root.folder !== ""
            y: 42
            color: Theme.muted
            text: root.view ? S.human(root.view.total) + ", measured " + S.ago(root.view.at, Date.now()) + (root.busy ? ". Measuring again now." : ".")
                : "Measuring. A big drive takes about a minute; you can close this meanwhile."
        }

        Flickable {
            id: list
            visible: root.folder !== ""
            anchors { fill: parent; topMargin: 76 }
            contentHeight: rows.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: rows
                width: list.width
                spacing: 4
                Repeater {
                    model: !root.view ? [] : root.view.rows.slice(0, 40)
                        .concat(root.view.rest > 1e6 ? [{ name: "Everything smaller", path: "", bytes: root.view.rest, dir: false }] : [])
                        .concat(root.hidden > 5e8 ? [{ name: "Only the administrator can look inside", path: "", bytes: root.hidden, dir: false }] : [])
                    Plate {
                        id: row
                        required property var modelData
                        readonly property string hint: S.hint(modelData.name)
                        width: rows.width
                        height: 50
                        color: Qt.alpha(Theme.paper, modelData.dir && rowOver.containsMouse ? 0.13 : 0.05)
                        Rectangle {   // its share of this folder
                            anchors { left: parent.left; bottom: parent.bottom; leftMargin: 14; bottomMargin: 6 }
                            width: Math.max(3, (parent.width - 28) * Math.min(1, row.modelData.bytes / Math.max(1, root.view ? root.view.total + root.hidden : 1)))
                            height: 3; radius: 1.5
                            color: row.modelData.path ? Theme.you : Theme.muted
                        }
                        Label { id: rowName; x: 14; y: 11; width: Math.min(implicitWidth, row.width - 150 - (row.hint ? 270 : 0)); elide: Text.ElideMiddle; text: row.modelData.name; weight: row.modelData.dir ? 600 : 500; color: row.modelData.path ? Theme.paper : Theme.muted }
                        Label { visible: row.hint !== ""; anchors { left: rowName.right; leftMargin: 14; baseline: rowName.baseline } width: 256; elide: Text.ElideRight; text: row.hint; font.pixelSize: 14; color: Theme.muted }
                        Label { anchors { right: parent.right; rightMargin: 14; baseline: rowName.baseline } text: S.human(row.modelData.bytes) + (row.modelData.dir ? "  ›" : ""); color: Theme.paper }
                        MouseArea { id: rowOver; anchors.fill: parent; enabled: row.modelData.dir; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.go(row.modelData.path) }
                    }
                }
            }
        }
    }
}
