pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import qs.core
import qs.services.copilot
import qs.services.hypr
import qs.services.library
import qs.services.light
import qs.services.media
import qs.services.pomodoro
import "../../services/web/web.js" as W
import "../../services/copilot/copilot.js" as C
import "icons.js" as I
import "shape.js" as S

// The open shape: one search field, a tab for each page, and pages that all have the same size, so nothing jumps.
// Typing replaces the page with what was found; on the YouTube list it searches YouTube.
Column {
    id: menu

    property bool active: false          // open: read values, keep the song's line moving
    property bool dryRun: false
    property var quest: null
    property bool questStarted: false
    property bool questReportable: false
    readonly property var opts: (Settings.module("shape") || { options: {} }).options
    signal act(var item)
    signal questStart()
    signal questDone()
    signal dismiss()

    // ---- pages ----
    readonly property var pages: S.pages(opts)
    property string page: "home"
    property string source: "now"        // the list on the media page
    function go(id) { if (pages.some(p => p.id === id)) page = id; clear() }
    function turn(by) { const n = pages.length; go(pages[(Math.max(0, pages.findIndex(p => p.id === page)) + by + n) % n].id) }
    onPagesChanged: if (!pages.some(p => p.id === page)) page = "home"

    // ---- finding ----
    property string query: ""
    property int selected: -1            // -1: nothing picked yet
    property bool pinning: false         // the next app picked goes on the row of apps
    readonly property bool tube: page === "media" && source === "youtube" && !pinning
    readonly property bool asking: page === "helper" && !pinning
    readonly property bool finding: pinning || (query !== "" && !tube && !asking)
    readonly property var panels: [["All apps", "cmdline", "toggle"], ["Settings", "menu", "open"], ["Notifications", "center", "toggle"], ["Quick settings", "quick", "toggle"], ["Cockpit", "cockpit", "toggle"],
        ["Music", "music", "open"], ["Pomodoro", "pomodoro", "toggle"], ["Hunter", "hunter", "toggle"], ["Agents", "crew", "toggle"], ["Storage", "storehouse", "toggle"], ["Projector and screens", "display", "toggle"], ["Sound and microphone", "menu", "open", "sound"], ["Keys", "keys", "toggle"], ["Computer health", "telemetry", "toggle"], ["Phone", "phone", "toggle"], ["Next wallpaper", "world", "picture"], ["Dark or light", "world", "mode"], ["Lock", "gate", "lock"]]
        .map(p => ({ label: p[0], kind: "panel", target: p[1], action: p[2], arg: p[3] }))
    readonly property var worldItems: Worlds.ids.filter(i => i !== Worlds.shown).map(i => ({ label: Worlds.worlds[i].name, kind: "world", id: i }))
    readonly property var windows: active ? Hyprland.toplevels.values.map(t => ({ label: t.title || "Window", also: [String((t.lastIpcObject || {}).class || "").split(".").pop()], kind: "window", address: t.address, cls: (t.lastIpcObject || {}).class || "" })) : []
    readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ label: e.name, also: [e.genericName || ""].concat(e.keywords || []).filter(k => k), kind: "app", entry: e }))
    readonly property var asked: { const r = W.read(pinning ? "" : query); return opts.helper === false ? { only: r.only && r.places[0].id !== "helper", places: r.places.filter(p => p.id !== "helper") } : r }
    readonly property var results: !active || !finding || asked.only ? [] : query ? S.search(pinning ? apps : windows.concat(apps, worldItems, panels, pages.map(p => ({ label: p.label, kind: "page", id: p.id }))), query, 10) : []
    readonly property var picks: finding ? results.concat(asked.places) : []   // what the arrow keys walk through
    onQueryChanged: { selected = query && !tube && !asking ? 0 : -1; if (asking && query) Copilot.wake() }   // it wakes while the question is typed
    function clear() { pinning = false; field.text = ""; selected = -1; field.forceActiveFocus() }
    function pick(i) {
        const r = picks[i]
        if (tube) Library.search(query)
        else if (asking) { if (query.trim() && !Copilot.busy) { Copilot.ask(query); field.text = "" } }
        else if (!r) return
        else if (pinning) { pin(r.entry.id); go("desktops") }
        else if (r.kind === "page") go(r.id)
        else if (r.kind === "web" && r.id === "youtube" && r.q) { source = "youtube"; go("media"); field.text = r.q; Library.search(r.q) }
        else if (r.kind === "web" && r.id === "helper") { go("helper"); if (Copilot.busy) field.text = r.q; else Copilot.ask(r.q) }
        else act(r)
    }

    // ---- the row of apps ----
    readonly property var pinned: (Array.isArray(opts.pins) ? opts.pins : []).map(id => apps.find(a => a.entry.id === id)).filter(Boolean).slice(0, 9)
    function pin(id) {
        const p = Array.isArray(opts.pins) ? opts.pins : []
        Settings.put("shape", "pins", p.indexOf(id) >= 0 ? p.filter(x => x !== id) : p.concat([id]))
    }
    function fill(text) { field.text = text; field.forceActiveFocus() }
    function startPinning() { clear(); pinning = true }
    property var icons: ({})             // icon name -> file, found by services/apps/icons.py for the drawer
    FileView { id: iconFile; path: Paths.cache + "/icons.json"; printErrors: false; onLoaded: try { menu.icons = JSON.parse(text()) } catch (e) { /* being written: next time */ } }
    function iconFor(name) { return icons[name] ? "file://" + icons[name] : "" }
    function iconOf(cls) { const e = cls ? DesktopEntries.heuristicLookup(cls) : null; return e ? iconFor(e.icon) : "" }

    // ---- light, sound and the song's line ----
    readonly property real light: Light.value
    property real songAt: 0
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasSound: !!sink && !!sink.audio
    readonly property real sound: hasSound ? (sink.audio.muted ? 0 : sink.audio.volume) : 0
    function setSound(v) { if (dryRun || !hasSound) return; sink.audio.muted = false; sink.audio.volume = v }
    function setLight(v) { if (!dryRun) Light.set(v) }
    function send(cmd) { if (!dryRun) Hypr.dispatch(cmd) }
    function reset(at) {
        const first = at || (opts.start === "last" ? page : opts.start)
        page = pages.some(p => p.id === first) ? first : "home"
        clear()
        Light.read()
        iconFile.reload()
        Hyprland.refreshToplevels()
        songAt = Media.progress()
    }
    PwObjectTracker { objects: menu.active && menu.sink ? [menu.sink] : [] }
    // rule-exception: R4 the song's line moves once a second, only while the panel is open and something plays
    Timer { interval: 1000; repeat: true; running: menu.active && Media.playing; onTriggered: menu.songAt = Media.progress() }
    Connections { target: Media; function onTitleChanged() { menu.songAt = Media.progress() } }
    Binding { target: Pomodoro; property: "watched"; value: menu.active && menu.page === "home" }

    spacing: 12

    Item {   // search
        width: menu.width; height: 50
        Rectangle {
            anchors { fill: parent; rightMargin: 58 }
            topLeftRadius: Theme.corners[0] * .6; topRightRadius: Theme.corners[1] * .6; bottomRightRadius: Theme.corners[2] * .6; bottomLeftRadius: Theme.corners[3] * .6
            color: Qt.alpha(Theme.paper, .09)
            LineIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 20; path: menu.tube ? W.PLACES.youtube.icon : menu.asking ? I.helper : I.search; color: Theme.paper }
            TextInput {
                id: field
                anchors { left: parent.left; leftMargin: 48; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                clip: true
                focus: true
                maximumLength: 1000
                renderType: TextInput.NativeRendering
                font { family: Theme.fontRead; pixelSize: 18; weight: 500; variableAxes: ({ wght: 500 }) }
                color: Theme.paper; selectionColor: Theme.hot; selectedTextColor: Theme.hotFg
                readonly property string hint: menu.pinning ? "Which app? Type its name" : menu.tube ? "Search YouTube, then press Enter" : menu.asking ? C.kind(Copilot.kind).hint : "Open, switch to or search for anything"
                Accessible.name: hint
                onTextChanged: menu.query = text
                function move(by) { const n = menu.picks.length; if (n) menu.selected = menu.selected < 0 ? (by > 0 ? 0 : n - 1) : (menu.selected + by + n) % n }
                Keys.onPressed: e => {
                    const edge = cursorPosition === text.length
                    if (!menu.finding && (e.key === Qt.Key_Tab || (e.key === Qt.Key_Right && !text))) menu.turn(1)
                    else if (!menu.finding && (e.key === Qt.Key_Backtab || (e.key === Qt.Key_Left && !text))) menu.turn(-1)
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (e.key === Qt.Key_Right && edge)) move(1)
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (e.key === Qt.Key_Left && (edge && menu.selected > 0))) move(-1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) menu.pick(menu.selected)
                    else if (e.key === Qt.Key_Escape && menu.pinning) menu.clear()
                    else if (e.key === Qt.Key_Escape) menu.dismiss()
                    else return
                    e.accepted = true
                }
                Words { visible: !field.text; anchors.verticalCenter: parent.verticalCenter; text: field.hint; font.pixelSize: 18; opacity: .72 }
            }
        }
        IconBtn { anchors.right: parent.right; size: 50; color: Qt.alpha(Theme.paper, .09); icon: W.PLACES.lens.icon; name: "Google Lens: choose a part of the screen"; onClicked: menu.act({ kind: "web", id: "lens", label: "Lens", q: "" }) }
    }
    Item {   // tabs
        id: tabs
        width: menu.width; height: 40
        readonly property real w: width / menu.pages.length
        Repeater {
            model: menu.pages
            Item {
                id: tab
                required property var modelData
                required property int index
                readonly property bool on: menu.page === modelData.id && !menu.finding
                x: index * tabs.w; width: tabs.w; height: 40
                opacity: on || tabArea.containsMouse ? 1 : .7
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.label
                Row {
                    anchors { centerIn: parent; verticalCenterOffset: -2 }
                    spacing: 9
                    LineIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; path: I[tab.modelData.id]; color: Theme.paper }
                    Words { anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.label; font.pixelSize: 16; heavy: tab.on ? 650 : 500 }
                }
                MouseArea { id: tabArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: menu.go(tab.modelData.id) }
            }
        }
        Rectangle { y: 39; width: parent.width; height: 1; color: Qt.alpha(Theme.paper, .16) }
        Rectangle {
            visible: !menu.finding
            y: 37; width: tabs.w; height: 3; radius: 1.5; color: Theme.hot
            x: Math.max(0, menu.pages.findIndex(p => p.id === menu.page)) * tabs.w
            Behavior on x { NumberAnimation { duration: Theme.motion.snap; easing.type: Easing.OutCubic } }
        }
    }
    Item {   // the page, or what was found
        id: stage
        width: menu.width; height: 396
        Repeater {
            model: menu.pages
            Loader {   // made on the first visit, then kept, so the next visit is instant
                id: slot
                required property var modelData
                readonly property bool on: menu.page === modelData.id && !menu.finding
                property bool seen: false
                onOnChanged: if (on && menu.active) seen = true
                Connections { target: menu; function onActiveChanged() { if (menu.active && slot.on) slot.seen = true } }
                anchors.fill: parent
                active: seen
                visible: on
                sourceComponent: ({ home: homeC, media: mediaC, desktops: desksC, computer: computerC, helper: helperC })[modelData.id]
            }
        }
        Component { id: homeC; HomePage { menu: menu_ } }
        Component { id: mediaC; MediaPage { menu: menu_ } }
        Component { id: desksC; DesksPage { menu: menu_ } }
        Component { id: helperC; HelperPage { menu: menu_ } }
        Component { id: computerC; ComputerPage { menu: menu_ } }
        Item {
            anchors.fill: parent
            visible: menu.finding
            Grid {
                width: parent.width
                flow: Grid.TopToBottom
                rows: 5; columns: 2
                columnSpacing: 12; rowSpacing: 8
                Repeater {
                    model: menu.results
                    Entry {
                        required property var modelData
                        required property int index
                        width: (stage.width - 12) / 2; height: 58
                        title: modelData.label
                        sub: ({ window: "Open window", app: "App", world: "World", panel: "OS Rise", page: "In this panel" })[modelData.kind]
                        app: modelData.kind === "app" ? menu.iconFor(modelData.entry.icon) : modelData.kind === "window" ? menu.iconOf(modelData.cls) : ""
                        icon: modelData.kind === "world" ? I.home : modelData.kind === "page" ? I[modelData.id] : I.desktops
                        on: index === menu.selected
                        onClicked: menu.pick(index)
                    }
                }
            }
            Words {
                visible: !menu.results.length
                y: 14; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                text: menu.pinning ? (menu.query ? "No app has that name." : "Type the name of an app to put it on your row. Esc goes back.") : menu.asked.only ? (menu.asked.places[0].id === "helper" ? "Enter asks the helper on this computer." : "Enter looks for “" + menu.asked.places[0].q + "” on " + menu.asked.places[0].label + ".")
                    : "Nothing here has that name. Look for it out there, or open All apps to find files and run commands."
                font.pixelSize: 17; opacity: .85
            }
            Row {   // look there for what is typed
                anchors.bottom: parent.bottom
                spacing: 12
                Repeater {
                    model: menu.asked.places
                    Btn {
                        required property var modelData
                        required property int index
                        width: (menu.width - 12 * (menu.asked.places.length - 1)) / menu.asked.places.length
                        icon: modelData.icon
                        text: modelData.id === "helper" ? "Ask the helper" : "Search " + modelData.label
                        main: menu.results.length + index === menu.selected
                        Accessible.name: text + ": " + modelData.q
                        onClicked: menu.pick(menu.results.length + index)
                    }
                }
            }
        }
    }
    Item {   // the other panels
        width: menu.width; height: 34
        Row {
            id: links
            x: -6
            spacing: (menu.width + 12 - links.children.reduce((a, c) => a + (c.implicitWidth || 0), 0)) / 6
            Repeater {
                model: [["All apps", "cmdline", "toggle"], ["Settings", "menu", "open"], ["Notifications", "center", "toggle"], ["Controls", "quick", "toggle"], ["World", "world", "next"], [Worlds.targetMode === "dark" ? "Light" : "Dark", "world", "mode"], ["Lock", "gate", "lock"]]
                Btn { required property var modelData; quiet: true; size: 15; text: modelData[0]; onClicked: menu.act({ kind: "panel", target: modelData[1], action: modelData[2] }) }
            }
        }
    }
    readonly property var menu_: menu
}
