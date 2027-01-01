pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.core
import qs.services.notifs
import qs.services.orca
import qs.services.hunter
import "cmdline.js" as C

// The app drawer: search on top, every control of the system, the worlds, the apps you use most and all apps in pages.
// Everything is made once and kept, so opening only shows it. Arrow keys walk through all of it; typing searches.
Engine {
    id: root

    readonly property real side: Math.max(48, width * 0.055)
    readonly property int cols: Math.max(4, Math.min(11, Math.floor((width - 2 * side) / 165)))
    readonly property int pageRows: Math.max(1, Math.floor(pager.height / 122))
    readonly property int cellH: Math.max(122, Math.min(142, pager.height / pageRows))
    readonly property int perPage: cols * pageRows
    readonly property var shownApps: apps.filter(a => habits.hidden.indexOf(a.id) < 0)
    readonly property var used: C.top(apps, habits, cols)
    readonly property int pages: Math.max(1, Math.ceil(shownApps.length / perPage))
    readonly property int controlCols: width - 2 * side - 40 >= C.CONTROLS.length * 88 ? C.CONTROLS.length : Math.ceil(C.CONTROLS.length / 2)
    readonly property var zones: [{ id: "controls", n: C.CONTROLS.length, cols: controlCols }, { id: "worlds", n: worlds.length, cols: Math.max(1, worlds.length) },
                                  { id: "used", n: used.length, cols: cols }, { id: "apps", n: shownApps.length, cols: cols, rows: pageRows }]
    readonly property var lists: ({ controls: C.CONTROLS, worlds: worlds, used: used, apps: shownApps })
    readonly property var badges: ({ center: Notifs.history.length, crew: Orca.counts.needs, hunter: Hunter.view.left })
    readonly property bool searching: query !== ""
    property var sel: null               // { zone, i }: what the arrow keys point at
    property var menuFor: null           // the app whose menu is open

    onFilled: field.forceActiveFocus()
    onSearchingChanged: { menuFor = null; sel = null }

    function opened() {
        reset()
        sel = null
        menuFor = null
        pager.currentIndex = 0
        pager.positionViewAtBeginning()
        field.forceActiveFocus()
        arrive.restart()
    }
    function isOn(zone, i) { return sel !== null && sel.zone === zone && sel.i === i }
    function step(key) {
        if (searching) { selected = Math.max(0, Math.min(rows.length - 1, selected + (key === "down" ? 1 : key === "up" ? -1 : 0))); return }
        sel = C.move(sel, key, zones, pager.currentIndex)
        if (sel && sel.zone === "apps") pager.currentIndex = Math.floor(sel.i / perPage)
    }
    function flip(d) { pager.currentIndex = Math.max(0, Math.min(pages - 1, pager.currentIndex + d)); sel = null }
    function openMenu(app, from, x, y) {
        const p = from.mapToItem(root, x, y)
        menu.x = Math.max(30, Math.min(width - menu.width - 30, p.x))
        menu.y = Math.max(30, Math.min(height - menu.height - 30, p.y))
        menuFor = app
    }

    Rectangle { anchors.fill: parent; color: Theme.ink }
    Image { anchors.fill: parent; source: Theme.glass; fillMode: Image.PreserveAspectCrop; opacity: Theme.ink.hslLightness < 0.5 ? 0.24 : 0.34; asynchronous: true }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: root.done() }   // beside everything: close

    // ---- search
    Item {
        id: search
        anchors.horizontalCenter: parent.horizontalCenter
        y: 46
        width: Math.min(780, parent.width - 2 * root.side)
        height: 62
        transform: Translate { id: searchY }
        Frame { anchors.fill: parent }
        readonly property int drop: Theme.shape === "parchment" ? 5 : 0   // clear of the roll
        LineIcon { x: 22; anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: search.drop } size: 26; color: Theme.you; path: "M10.5 3.5a7 7 0 1 0 0 14a7 7 0 1 0 0-14 M15.6 15.6L21 21" }
        TextInput {
            id: field
            anchors { left: parent.left; leftMargin: 64; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter; verticalCenterOffset: search.drop }
            text: root.query
            onTextEdited: root.query = text
            focus: true
            clip: true
            font.family: Theme.fontRead
            font.pixelSize: 22
            font.variableAxes: ({ "wght": 500 })
            color: Theme.paper
            selectionColor: Theme.hot
            selectedTextColor: Theme.hotFg
            Keys.onPressed: ev => {
                const key = ({ [Qt.Key_Down]: "down", [Qt.Key_Up]: "up", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right" })[ev.key]
                if (ev.key === Qt.Key_Escape && root.menuFor) root.menuFor = null
                else if (key && (!root.searching || key === "down" || key === "up")) root.step(key)
                else if (ev.key === Qt.Key_Tab) root.step("down")
                else if (ev.key === Qt.Key_PageDown) root.flip(1)
                else if (ev.key === Qt.Key_PageUp) root.flip(-1)
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) root.execute(root.searching ? root.rows[root.selected] : root.sel ? root.lists[root.sel.zone][root.sel.i] : null)
                else return
                ev.accepted = true
            }
            Label { visible: !field.text; anchors.verticalCenter: parent.verticalCenter; text: "Search, or tell an agent what to do"; font.pixelSize: 22; color: Theme.muted }
        }
    }

    // ---- what you typed
    Item {
        visible: root.searching
        anchors { horizontalCenter: parent.horizontalCenter; top: search.bottom; topMargin: 48 }
        width: Math.min(900, parent.width - 2 * root.side)
        height: hits.implicitHeight + 40
        Frame { anchors.fill: parent }
        Column {
            id: hits
            x: 20; y: 20
            width: parent.width - 40
            spacing: 2
            Label { visible: root.results.length === 0; width: parent.width; height: 60; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "Nothing by that name. Start with / for files, > for copied text, or “claude” for an agent."; elide: Text.ElideRight; color: Theme.muted }
            Repeater {
                model: root.searching ? root.results : []
                ResultRow {
                    width: hits.width
                    on: index === root.selected
                    onHovered: (x, y) => root.point(x, y, index)
                    onPicked: root.execute(modelData)
                    onMenu: (x, y) => { if (modelData.kind === "app") root.openMenu(modelData, this, x, y) }
                }
            }
        }
    }

    // ---- nothing typed: everything there is
    Item {
        id: browse
        anchors { fill: parent; topMargin: 146 }
        visible: !root.searching

        Item {
            id: panel
            x: root.side; width: parent.width - 2 * root.side
            height: panelCol.implicitHeight + 40
            transform: Translate { id: panelY }
            Frame { anchors.fill: parent }
            Column {
                id: panelCol
                x: 20; y: 22
                width: parent.width - 40
                spacing: 16

                Grid {
                    id: controls
                    columns: root.controlCols
                    rowSpacing: 10
                    Repeater {
                        model: C.CONTROLS
                        Item {
                            id: ctl
                            required property var modelData
                            required property int index
                            readonly property bool asking: root.confirm !== "" && root.confirm === modelData.action
                            readonly property bool on: root.isOn("controls", index)
                            readonly property color tone: modelData.agent ? Theme.agent : Theme.you
                            readonly property int badge: root.badges[modelData.id] || 0
                            width: panelCol.width / root.controlCols
                            height: 90
                            Plate {
                                id: key
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 60; height: 60
                                k: 0.7
                                color: ctl.asking ? Theme.hot : Qt.alpha(ctl.on || over.containsMouse ? ctl.tone : Theme.paper, ctl.on || over.containsMouse ? 0.30 : 0.10)
                                border.color: ctl.on || over.containsMouse ? ctl.tone : Qt.alpha(Theme.paper, 0.16)
                                scale: over.pressed ? 0.92 : 1
                                Behavior on scale { NumberAnimation { duration: Theme.motion.fade } }
                                LineIcon { anchors.centerIn: parent; size: 30; path: ctl.modelData.icon; color: ctl.asking ? Theme.hotFg : ctl.modelData.agent ? Theme.agent : Theme.paper }
                                Rectangle {
                                    visible: ctl.badge > 0
                                    x: parent.width - width / 2 - 6; y: -7
                                    width: Math.max(22, count.implicitWidth + 12); height: 22; radius: 11
                                    color: ctl.modelData.agent ? Theme.agent : Theme.hot
                                    Label { id: count; anchors.centerIn: parent; text: ctl.badge > 99 ? "99+" : ctl.badge; font.pixelSize: 14; weight: 700; color: ctl.modelData.agent ? Theme.abyss : Theme.hotFg }
                                }
                            }
                            Label { anchors { top: key.bottom; topMargin: 6; left: parent.left; right: parent.right } horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ctl.asking ? "Sure?" : ctl.modelData.label; font.pixelSize: 15; color: ctl.asking ? Theme.you : Theme.paper }
                            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.execute(ctl.modelData); onExited: if (ctl.asking) root.confirm = "" }
                        }
                    }
                }
                Row {
                    id: worldRow
                    readonly property real cell: Math.min(236, (panelCol.width - 14 * (root.worlds.length - 1)) / Math.max(1, root.worlds.length))
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14
                    Repeater {
                        model: root.worlds
                        Item {
                            id: wt
                            required property var modelData
                            required property int index
                            readonly property bool lit: root.isOn("worlds", index) || hov.containsMouse
                            width: worldRow.cell; height: Math.round(worldRow.cell * 0.46)
                            scale: hov.pressed ? 0.96 : lit ? 1.04 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.motion.fade } }
                            ClippingRectangle {
                                anchors.fill: parent
                                color: Theme.panel
                                topLeftRadius: rim.topLeftRadius; topRightRadius: rim.topRightRadius; bottomLeftRadius: rim.bottomLeftRadius; bottomRightRadius: rim.bottomRightRadius
                                Image { anchors.fill: parent; source: Worlds.pictureUrl(wt.modelData.id, 0, "image"); sourceSize: Qt.size(480, 300); fillMode: Image.PreserveAspectCrop; verticalAlignment: Image.AlignTop; asynchronous: true }
                                Rectangle {
                                    anchors { left: parent.left; bottom: parent.bottom }
                                    width: parent.width; height: 28
                                    color: Qt.alpha(Theme.panel, 0.90)
                                    Label { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 16); elide: Text.ElideRight; text: wt.modelData.label; font.pixelSize: 15; weight: 600 }
                                }
                            }
                            Plate { id: rim; anchors.fill: parent; k: 0.6; color: "transparent"; border.width: wt.lit || wt.modelData.id === Worlds.target ? 3 : 1; border.color: wt.lit || wt.modelData.id === Worlds.target ? Theme.you : Qt.alpha(Theme.paper, 0.25) }
                            MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.execute(wt.modelData) }
                        }
                    }
                }
            }
        }

        Item {
            id: most
            visible: root.used.length > 0
            anchors { top: panel.bottom; topMargin: 30 }
            x: root.side; width: parent.width - 2 * root.side
            height: visible ? 132 : 0
            transform: Translate { id: mostY }
            Row {
                Repeater {
                    model: root.used
                    AppTile {
                        required property int index
                        width: most.width / root.cols; height: 120
                        on: root.isOn("used", index)
                        onPicked: root.execute(modelData)
                        onMenu: (x, y) => root.openMenu(modelData, this, x, y)
                    }
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(Theme.paper, 0.22) }
        }

        ListView {
            id: pager
            anchors { top: most.bottom; topMargin: most.visible ? 20 : 4; left: parent.left; right: parent.right; bottom: dots.top; bottomMargin: 6 }
            orientation: ListView.Horizontal
            snapMode: ListView.SnapOneItem
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: Theme.motion.slash
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: Math.max(0, width * 12)      // every page stays made
            model: root.pages
            transform: Translate { id: pagerY }
            onMovementStarted: root.sel = null
            delegate: Item {
                id: page
                required property int index
                width: pager.width; height: pager.height
                Grid {
                    x: root.side
                    columns: root.cols
                    Repeater {
                        model: root.shownApps.slice(page.index * root.perPage, (page.index + 1) * root.perPage)
                        AppTile {
                            required property int index
                            width: (pager.width - 2 * root.side) / root.cols; height: root.cellH
                            on: root.isOn("apps", page.index * root.perPage + index)
                            onPicked: root.execute(modelData)
                            onMenu: (x, y) => root.openMenu(modelData, this, x, y)
                        }
                    }
                }
            }
        }
        // One page for each notch or swipe, however long the swipe coasts.
        WheelHandler {
            property real sum: 0
            property double last: 0
            property bool spent: false
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: ev => {
                const now = Date.now(), d = Math.abs(ev.angleDelta.x) > Math.abs(ev.angleDelta.y) ? ev.angleDelta.x : ev.angleDelta.y
                if (now - last > 140 || Math.abs(d) >= 120) { sum = 0; spent = false }
                last = now
                sum += d
                if (!spent && Math.abs(sum) >= 60) { spent = true; root.flip(sum < 0 ? 1 : -1) }
            }
        }
        Row {
            id: dots
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 22 }
            height: 24
            spacing: 4
            visible: root.pages > 1
            Repeater {
                model: root.pages
                Item {
                    id: dot
                    required property int index
                    width: 24; height: 24
                    Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: dot.index === pager.currentIndex ? Theme.you : Qt.alpha(Theme.paper, 0.35); scale: dot.index === pager.currentIndex ? 1.3 : 1 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.flip(dot.index - pager.currentIndex) }
                }
            }
        }
    }

    // ---- an app's own menu (right click or a long press)
    MouseArea { anchors.fill: parent; visible: root.menuFor !== null; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: root.menuFor = null }
    Item {
        id: menu
        visible: root.menuFor !== null
        width: 240
        height: entries.implicitHeight + 28
        Frame { anchors.fill: parent; mark: false }
        Column {
            id: entries
            x: 14; y: 14
            width: parent.width - 28
            Repeater {
                model: root.menuFor ? [["open", "Open"], ["pinned", root.habits.pinned.indexOf(root.menuFor.id) < 0 ? "Pin to top" : "Unpin"], ["hidden", root.habits.hidden.indexOf(root.menuFor.id) < 0 ? "Hide from drawer" : "Show in drawer"]] : []
                Plate {
                    id: entry
                    required property var modelData
                    width: entries.width; height: 40
                    color: em.containsMouse ? Qt.alpha(Theme.you, 0.26) : "transparent"
                    Label { x: 14; anchors.verticalCenter: parent.verticalCenter; text: entry.modelData[1]; font.pixelSize: 17 }
                    MouseArea {
                        id: em
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const app = root.menuFor
                            root.menuFor = null
                            if (entry.modelData[0] === "open") root.execute(app)
                            else root.save(C.flip(root.habits, entry.modelData[0], app.id))
                        }
                    }
                }
            }
        }
    }

    // ---- entrance: four parts, a breath apart, done in under 400 ms
    component Rise: SequentialAnimation {
        id: rise
        property var part
        property var shift
        property int after: 0
        property real from: 26
        PropertyAction { target: rise.part; property: "opacity"; value: 0 }
        PauseAnimation { duration: rise.after }
        ParallelAnimation {
            NumberAnimation { target: rise.part; property: "opacity"; from: 0; to: 1; duration: Theme.motion.snap }
            NumberAnimation { target: rise.shift; property: "y"; from: rise.from; to: 0; duration: Theme.motion.snap; easing.type: Easing.OutCubic }
        }
    }
    ParallelAnimation {
        id: arrive
        Rise { part: search; shift: searchY; from: -18 }
        Rise { part: panel; shift: panelY; after: 35 }
        Rise { part: most; shift: mostY; after: 80 }
        Rise { part: pager; shift: pagerY; after: 120 }
    }
}
