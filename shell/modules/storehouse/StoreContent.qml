pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.services.storage
import qs.services.sys
import qs.services.orca
import "../../services/storage/storage.js" as S

// Storage manager (spec 5.10). Drives: every drive and what fills it. Free up space: caches, trash, old builds; each
// shows what it frees and asks first. Memory: RAM and swap, top apps (Orca counts as one).
Item {
    id: root

    readonly property string moduleId: "storehouse"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property var tabs: ["Drives", "Free up space", "Memory"]
    property string tab: tabs[0]
    property string pending: ""          // action shown with its size, waiting for the confirm press
    property var preview: null
    property bool dryRun: false
    signal ran(var cmd)

    function run(cmd) { ran(cmd); if (!dryRun) Quickshell.execDetached(cmd) }

    readonly property var cats: Storage.breakdown && Storage.breakdown.categories ? Storage.breakdown.categories : []
    readonly property real freeable: cats.reduce((a, c) => a + (c.all ? c.all.bytes : c.id === "trash" || c.id === "builds" ? c.bytes : 0), 0)
    readonly property string news: {
        const l = Storage.lastClean
        if (Storage.cleaning) return pending && !preview ? "Checking how much that frees…" : "Clearing…"
        if (preview) return preview.terminal ? "Opens a terminal and asks for your password. Press again to start." : (preview.bytes ? "Frees " + S.human(preview.bytes) + ". " : "") + "Press again to do it."
        return !l ? "" : l.error ? l.error : l.dryRun ? "" : l.bytes ? "Freed " + S.human(l.bytes) + "." : "Done."
    }
    onTabChanged: { pending = ""; preview = null; if (tab === tabs[1] && !Storage.scanning) Storage.scan() }

    // First press: dry run (what it frees). Second press on the same action: do it.
    function ask(action) {
        if (Storage.cleaning) return "busy"
        if (pending === action && preview) {
            pending = ""
            if (action.indexOf("nix-gc:") === 0 && preview && preview.terminal) run(["kitty", "--title", "Storehouse: Nix GC", "sh", "-c", preview.terminal + "; echo; read -r -p 'Done. Enter to close. ' _"])
            else Storage.clean(action, true)
            preview = null
            return "done"
        }
        pending = action
        preview = null
        Storage.clean(action, false)
        return "confirm"
    }
    readonly property var tops: Hyprland.toplevels.values.map(t => ({ address: t.address, pid: (t.lastIpcObject || {}).pid || 0 }))
    Timer { id: recount; interval: 800; onTriggered: root.loadApps() }   // the closed apps need a moment to leave
    function loadApps() { Hyprland.refreshToplevels(); Storage.loadProcs() }
    function closeFinishedAgents() { Orca.crew.filter(m => m.state === "finished").forEach(m => Orca.close(m.handle)) }
    function opened() { Storage.refresh(); Storage.loadDrives(); if (tab === tabs[1]) Storage.scan(); loadApps(); Sys.watch() }
    function closed() { Sys.unwatch() }

    Connections {
        target: Storage
        function onLastCleanChanged() {
            const r = Storage.lastClean
            if (r && r.dryRun && r.action === root.pending) root.preview = r
            if (r && r.error) root.pending = ""
            if (r && !r.dryRun && !r.error) Storage.scan()
        }
    }

    Frame { anchors.fill: parent; accent: Theme.you }

    component Act: Chip {   // first press shows what it frees, the second does it
        property var item: null
        property string words: "Clear"
        readonly property bool mine: item !== null && !!item.action && root.pending === item.action
        visible: item !== null && !!item.action
        text: mine ? (root.preview ? "Sure?" : "…") : words
        active: mine
        onClicked: root.ask(item.action)
    }

    Item {
        id: head
        x: 26; y: 22
        width: parent.width - 52
        height: 40
        PanelTitle { width: parent.width; glyph: "蔵"; text: "Storage" }
        Segmented { anchors.right: parent.right; choices: root.tabs; current: root.tab; onPicked: v => root.tab = v }
    }

    Drives {
        visible: root.tab === root.tabs[0]
        anchors { top: head.bottom; topMargin: 20; left: parent.left; leftMargin: 26; right: parent.right; rightMargin: 26; bottom: parent.bottom; bottomMargin: 22 }
        onOpenFolder: path => root.run(["xdg-open", path])
    }

    Row {
        id: sum
        visible: root.tab === root.tabs[1]
        anchors { top: head.bottom; topMargin: 18; left: parent.left; leftMargin: 26 }
        height: 40
        spacing: 16
        Label { anchors.verticalCenter: parent.verticalCenter; title: true; font.pixelSize: 21; text: Storage.breakdown ? "About " + S.human(root.freeable) + " can go" : "Looking for things that can go…" }
        Chip { anchors.verticalCenter: parent.verticalCenter; visible: Storage.breakdown !== null; text: Storage.scanning ? "Still looking…" : "Look again"; onClicked: Storage.scan() }
        Label { anchors.verticalCenter: parent.verticalCenter; text: root.news; color: Storage.lastClean && Storage.lastClean.error && !root.preview ? Theme.you : Theme.amber }
    }

    Flickable {
        id: flick
        visible: root.tab !== root.tabs[0]
        anchors { top: root.tab === root.tabs[1] ? sum.bottom : head.bottom; topMargin: 14; left: parent.left; leftMargin: 26; right: parent.right; rightMargin: 26; bottom: parent.bottom; bottomMargin: 18 }
        contentHeight: root.tab === root.tabs[1] ? free.implicitHeight : mem.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: free
            visible: root.tab === root.tabs[1]
            width: parent.width
            spacing: 20
            Repeater {
                model: root.cats
                Column {
                    id: cat
                    required property var modelData
                    width: free.width
                    spacing: 4
                    visible: modelData.items.length > 0 || !!modelData.error
                    Item {
                        width: cat.width
                        height: 40
                        Label { id: catName; title: true; anchors.verticalCenter: parent.verticalCenter; text: cat.modelData.label + (cat.modelData.bytes ? "  " + S.human(cat.modelData.bytes) : ""); font.pixelSize: 19 }
                        Label { anchors { left: catName.right; leftMargin: 16; right: allChip.left; rightMargin: 12; baseline: catName.baseline } elide: Text.ElideRight; text: cat.modelData.error || cat.modelData.note || ""; font.pixelSize: 14; color: cat.modelData.error ? Theme.amber : Theme.muted }
                        Act { id: allChip; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } item: cat.modelData.all || null; words: cat.modelData.all ? "Clear all (" + S.human(cat.modelData.all.bytes) + ")" : "" }
                    }
                    Repeater {
                        model: cat.modelData.items.slice(0, 12)
                        Plate {
                            id: it
                            required property var modelData
                            width: cat.width
                            height: 44
                            color: Qt.alpha(Theme.paper, 0.05)
                            Label { id: itName; x: 14; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 560); elide: Text.ElideMiddle; text: it.modelData.label }
                            Label { anchors { left: itName.right; leftMargin: 14; baseline: itName.baseline } text: it.modelData.note || ""; font.pixelSize: 14; color: Theme.muted }
                            Label { anchors { right: parent.right; rightMargin: 128; baseline: itName.baseline } text: it.modelData.bytes ? S.human(it.modelData.bytes) : ""; color: Theme.muted }
                            Act { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } item: it.modelData.note === "in use now" ? null : it.modelData; words: it.modelData.action && it.modelData.action.indexOf("trash-file:") === 0 ? "To trash" : "Clear" }
                        }
                    }
                }
            }
        }
        Column {
            id: mem
            visible: root.tab === root.tabs[2]
            width: parent.width
            spacing: 12
            Row {
                spacing: 60
                leftPadding: 20
                bottomPadding: 50
                Gauge { width: 100; height: 100; value: Sys.mem.total ? Sys.mem.used / Sys.mem.total : 0; label: Math.round(value * 100) + "%"; caption: "RAM " + S.human(Sys.mem.used * 1024) }
                Gauge { width: 100; height: 100; value: Sys.mem.swapTotal ? Sys.mem.swapUsed / Sys.mem.swapTotal : 0; label: Math.round(value * 100) + "%"; caption: "Swap " + S.human(Sys.mem.swapUsed * 1024) }
            }
            Row {
                spacing: 8
                Chip { text: "Refresh"; onClicked: root.loadApps() }
                Chip { text: "Close finished agent panes"; accent: Theme.agent; onClicked: root.closeFinishedAgents() }
            }
            Repeater {
                model: Storage.procs.slice(0, 12)
                Item {
                    id: p
                    required property var modelData
                    readonly property var windows: S.windows(modelData, root.tops)
                    readonly property bool sure: root.pending === "close:" + modelData.app
                    width: mem.width
                    height: 40
                    Label { y: 8; text: p.modelData.app + (p.modelData.count > 1 ? " ×" + p.modelData.count : ""); color: p.modelData.app === "Orca" ? Theme.agent : Theme.paper }
                    Label { y: 8; anchors.right: parent.right; anchors.rightMargin: Math.max(100, closer.visible ? closer.width + 14 : 0); text: S.human(p.modelData.rss * 1024); font.pixelSize: 15; color: Theme.muted }
                    Chip {
                        id: closer
                        anchors.right: parent.right
                        visible: p.windows.length > 0
                        text: !p.sure ? "Close" : p.modelData.app === "Orca" ? "Stop all agents?" : "Sure?"
                        active: p.sure
                        onClicked: {
                            root.pending = p.sure ? "" : "close:" + p.modelData.app
                            if (root.pending) return
                            p.windows.forEach(w => root.run(["hyprctl", "dispatch", "closewindow", "address:0x" + w]))
                            recount.restart()
                        }
                    }
                }
            }
        }
    }
}
