pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "../../core/js/settings.js" as S
import "../../core/js/nixexport.js" as N
import "apps.js" as Apps
import "model.js" as Model
import "presets.js" as P

// Settings, like a phone's: pages at the left, large rows at the right, search on top. Module pages are generated
// from the manifests, so a new module or option appears by itself. Every edit saves and applies at once.
Item {
    id: menu

    readonly property string moduleId: "menu"
    readonly property var rows: Model.rows(Registry.manifests, Settings.resolved, Registry.status)
    readonly property var pages: Model.pages(rows)
    property string picked: "worlds"     // a page, or a module (its own page)
    readonly property var section: rows.find(r => r.id === picked && !pages.some(p => p.id === picked)) || null
    readonly property var page: Model.pageOf(pages, picked)
    property string note: ""
    property bool showing: true          // the window is open
    property alias query: search.text
    readonly property var hits: Model.search(pages, Worlds.ids.map(i => ({ id: i, name: Worlds.worlds[i].name })), Apps.LIST, query)
    readonly property var presetNames: P.names({}, Settings.user)
    readonly property alias exporting: exporter.running

    onPickedChanged: { note = ""; view.contentY = 0 }
    function focusSearch() { search.input.forceActiveFocus() }
    function open(hit) {
        query = ""
        if (hit.world) Worlds.choose(hit.world, 0)
        picked = hit.target
    }
    function step(by) {
        const i = pages.findIndex(p => p.id === page.id)
        picked = pages[(i + by + pages.length) % pages.length].id
    }

    function applyPreset(name) {
        const pr = P.find({}, Settings.user, name)
        if (pr && Settings.save(P.apply(Settings.user, pr))) note = "Your look " + name + " is on."
    }
    function savePreset(name) { if (name.trim() && Settings.save(P.capture(Settings.user, name))) note = "Saved your look as " + name.trim() + "." }
    function setValue(id, key, value) { Settings.put(id, key, value) }
    function changed(id) { return S.changed(Settings.user, id, id === "world" ? ["current", "mode", "picture"] : []) }
    function reset(id) { Settings.save(S.reset(Settings.user, id, id === "world" ? ["current", "mode", "picture"] : [])) }
    function pinText() {
        const r = Settings.resolved
        return N.toNix({ safeMode: r.safeMode, modules: r.modules })
    }
    function pin() {
        copier.command = ["wl-copy", pinText()]
        copier.running = true
        note = "Copied as Nix. Paste it into your home-manager config to make this look permanent."
    }
    function exportWorld(id) {
        if (exporter.running) return
        note = "Exporting…"
        exporter.command = ["sh", "-c", 'mkdir -p "$1" && exec "$2" "$3" export "$4" "$1/$4.osrise"', "sh", Paths.home + "/Downloads", Paths.python, Paths.services + "/themes/os_rise_theme.py", id]
        exporter.running = true
    }

    Process { id: copier }
    Process {
        id: exporter
        stdout: StdioCollector { id: said }
        stderr: StdioCollector { id: failed }
        onExited: code => {
            const personal = said.text.indexOf("not for sharing") >= 0
            menu.note = code !== 0 ? "Not exported. " + failed.text.trim().replace(/^os-rise-theme: /, "")
                : "Saved in Downloads as " + command[command.length - 1] + ".osrise. " + (personal ? "Personal, not for sharing." : "You may share this one.")
        }
    }

    Frame { anchors.fill: parent; accent: Theme.you }

    // --- left: search and pages ---
    Field {
        id: search
        x: 24; y: 24
        width: 250; height: 46
        hint: "Search settings"
        input.focus: true
        input.onAccepted: if (menu.hits.length) menu.open(menu.hits[0])
        Keys.onDownPressed: menu.step(1)
        Keys.onUpPressed: menu.step(-1)
    }
    Column {
        id: nav
        anchors { left: search.left; right: search.right; top: search.bottom; topMargin: 18 }
        spacing: 4
        Repeater {
            model: menu.pages
            Rectangle {
                id: entry
                required property var modelData
                readonly property bool on: menu.page.id === modelData.id && !menu.query
                width: nav.width
                height: 52
                radius: Math.min(Theme.radius, 16)
                color: on ? Qt.alpha(Theme.you, 0.2) : over.containsMouse ? Qt.alpha(Theme.paper, 0.06) : "transparent"
                Rectangle { visible: entry.on; x: 6; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 22; radius: 2; color: Theme.you }
                MenuText { x: 22; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 50; text: entry.modelData.label; weight: entry.on ? 650 : 500 }
                Rectangle {   // amber: something on this page failed to load
                    visible: entry.modelData.rows.some(r => r.state === "failed")
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    width: 8; height: 8; rotation: 45
                    color: Theme.amber
                }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { menu.query = ""; menu.picked = entry.modelData.id } }
            }
        }
    }
    Button { anchors { left: search.left; bottom: parent.bottom; bottomMargin: 24 } width: search.width; quiet: true; text: "Copy as Nix"; onClicked: menu.pin() }
    Rectangle { anchors { top: parent.top; bottom: parent.bottom; left: search.right; topMargin: 24; bottomMargin: 24; leftMargin: 20 } width: 1; color: Theme.line }

    // --- right: the page ---
    Item {
        id: head
        anchors { left: search.right; leftMargin: 44; right: parent.right; rightMargin: 28; top: parent.top; topMargin: 24 }
        height: 58
        Button { id: back; visible: menu.section !== null && !menu.query; anchors.verticalCenter: parent.verticalCenter; quiet: true; text: "‹  " + menu.page.label; onClicked: menu.picked = menu.page.id }
        Column {
            anchors { left: back.visible ? back.right : parent.left; leftMargin: back.visible ? 18 : 0; right: parent.right; verticalCenter: parent.verticalCenter }
            MenuText { width: parent.width; text: menu.query ? "Search" : menu.section ? menu.section.label : menu.page.label; font.pixelSize: 25; weight: 650 }
            MenuText {
                width: parent.width
                text: Settings.parseError ? Settings.parseError + ". Changes are not saved until the file is fixed." : menu.query ? menu.hits.length + " found" : menu.note || (menu.section ? "Changes apply at once" : menu.page.hint)
                font.pixelSize: 15; weight: 450
                color: Settings.parseError ? Theme.amber : Theme.muted
            }
        }
    }
    Flickable {
        id: view
        anchors { left: head.left; right: head.right; top: head.bottom; topMargin: 16; bottom: parent.bottom; bottomMargin: 24 }
        contentHeight: body.item ? body.item.implicitHeight : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: body
            width: view.width
            sourceComponent: menu.query ? hitsC : menu.section ? sectionC : menu.page.id === "worlds" ? worldsC : menu.page.id === "apps" ? appsC : menu.page.id === "sound" ? soundC : menu.page.id === "screens" ? screensC : pageC
        }
    }

    // One part of the cockpit with its settings under it. A long one (the four quick modes) has its own page.
    component Section: Column {
        id: sec
        required property var modelData
        readonly property bool many: modelData.options.length > 14
        readonly property int choices: modelData.options.length + (modelData.variants.length > 1 ? 1 : 0)
        spacing: 6
        bottomPadding: 14
        Item {
            width: parent.width; height: 44
            MenuText { x: 4; anchors.verticalCenter: parent.verticalCenter; text: sec.modelData.label; font.pixelSize: 20; weight: 650 }
            Row {
                anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                spacing: 14
                Button { visible: menu.changed(sec.modelData.id); anchors.verticalCenter: parent.verticalCenter; quiet: true; text: "Reset"; onClicked: menu.reset(sec.modelData.id) }
                Toggle { visible: sec.modelData.canDisable && sec.modelData.id !== "world"; anchors.verticalCenter: parent.verticalCenter; checked: sec.modelData.enabled; onToggled: v => menu.setValue(sec.modelData.id, "enabled", v) }
            }
        }
        MenuText { visible: sec.modelData.state === "failed"; x: 4; width: parent.width - 8; wrapMode: Text.Wrap; text: "Failed to load. " + sec.modelData.error; font.pixelSize: 14; color: Theme.amber }
        SettingRow { visible: sec.many; title: sec.choices + " settings"; pressable: true; onClicked: menu.picked = sec.modelData.id; MenuText { text: "›"; font.pixelSize: 24; color: Theme.muted } }
        SettingRow {
            visible: !sec.many && sec.modelData.variants.length > 1
            title: "Style"
            Segmented { choices: sec.modelData.variants; current: sec.modelData.variant; onPicked: v => menu.setValue(sec.modelData.id, "variant", v) }
        }
        Repeater { model: sec.many ? [] : sec.modelData.options; OptionRow { onEdited: v => menu.setValue(sec.modelData.id, option.key, v) } }
    }
    Component {
        id: worldsC
        Column {
            id: wp
            spacing: 14
            WorldCard {
                width: parent.width; height: 262
                world: Worlds.target
                picture: Worlds.targetPicture
                big: true
                Button { text: Worlds.targetMode === "dark" ? "Light" : "Dark"; onClicked: Worlds.flip() }
                Button { visible: Worlds.count(Worlds.target) > 1; text: "Next wallpaper"; onClicked: Worlds.nextPicture() }
                Button { quiet: true; text: "Export"; opacity: menu.exporting ? 0.5 : 1; onClicked: menu.exportWorld(Worlds.target) }
            }
            Grid {
                columns: 3
                spacing: 14
                Repeater {
                    model: Worlds.ids.filter(i => i !== Worlds.target)
                    WorldCard {
                        required property string modelData
                        world: modelData
                        width: (wp.width - 28) / 3; height: 162
                        onChosen: Worlds.choose(world, 0)
                    }
                }
            }
            SettingRow {
                title: "Your own looks"
                sub: "Save how everything is set now, and come back to it later"
                Field { width: 230; hint: "Name this look"; input.onAccepted: { menu.savePreset(text); text = "" } }
            }
            Repeater {
                model: menu.presetNames
                SettingRow {
                    required property string modelData
                    title: modelData
                    pressable: true
                    onClicked: menu.applyPreset(modelData)
                    MenuText { text: "Use"; color: Theme.muted }
                }
            }
            Repeater { model: menu.page.rows; Section { width: wp.width } }
        }
    }
    Component {
        id: appsC
        Column {
            spacing: 8
            Repeater {
                model: Apps.LIST
                SettingRow {
                    id: app
                    required property var modelData
                    readonly property bool follows: modelData.level === "live" || modelData.level === "start"
                    title: modelData.name
                    sub: modelData.note
                    Rectangle {
                        width: lvl.implicitWidth + 26; height: 30; radius: 15
                        color: app.modelData.level === "live" ? Theme.hot : "transparent"
                        border.color: app.modelData.level === "live" ? Theme.hot : Theme.line
                        MenuText { id: lvl; anchors.centerIn: parent; text: Apps.LEVELS[app.modelData.level].label; font.pixelSize: 14; weight: 600; color: app.modelData.level === "live" ? Theme.hotFg : app.follows ? Theme.paper : Theme.muted }
                    }
                }
            }
            Repeater {
                model: ["live", "start", "yours", "frame"]
                MenuText { required property string modelData; x: 20; font.pixelSize: 14; weight: 450; color: Theme.muted; text: Apps.LEVELS[modelData].label + ": " + Apps.LEVELS[modelData].note }
            }
        }
    }
    Component { id: soundC; SoundPage { showing: menu.showing } }
    Component {
        id: screensC
        Column {
            spacing: 8
            ScreensPage { width: parent.width }
            Item { width: 1; height: 6 }
            Repeater { model: menu.page.rows; Section { width: parent ? parent.width : 0 } }
        }
    }
    Component {
        id: pageC
        Column {
            spacing: 8
            Repeater { model: menu.page.rows; Section { width: parent ? parent.width : 0 } }
        }
    }
    Component {
        id: sectionC
        Column {
            spacing: 8
            SettingRow {
                visible: menu.section !== null && menu.section.canDisable
                title: "On"
                sub: menu.section ? menu.section.error : ""
                subColor: Theme.amber
                pressable: true
                onClicked: menu.setValue(menu.section.id, "enabled", !menu.section.enabled)
                Toggle { checked: menu.section !== null && menu.section.enabled; onToggled: v => menu.setValue(menu.section.id, "enabled", v) }
            }
            SettingRow {
                visible: menu.section !== null && menu.section.variants.length > 1
                title: "Style"
                Segmented { choices: menu.section ? menu.section.variants : []; current: menu.section ? menu.section.variant : ""; onPicked: v => menu.setValue(menu.section.id, "variant", v) }
            }
            Repeater {
                model: menu.section ? menu.section.options : []
                OptionRow { onEdited: v => menu.setValue(menu.section.id, option.key, v) }
            }
        }
    }
    Component {
        id: hitsC
        Column {
            spacing: 8
            Repeater {
                model: menu.hits
                SettingRow { required property var modelData; title: modelData.title; sub: modelData.sub; pressable: true; onClicked: menu.open(modelData) }
            }
            MenuText { visible: !menu.hits.length; x: 20; text: "Nothing called that. Try a shorter word."; color: Theme.muted }
        }
    }
}
