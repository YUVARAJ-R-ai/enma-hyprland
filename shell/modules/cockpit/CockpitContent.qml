pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.core
import qs.services.sys
import qs.services.storage
import qs.services.orca
import qs.services.agents
import qs.services.hunter
import "cockpit.js" as C

// The cockpit: the wallpaper turns into its own line drawing and what matters is written on it.
// Everything is loaded beforehand; while hidden nothing runs and nothing is read.
Item {
    id: root

    readonly property string moduleId: "cockpit"
    property bool shown: false
    readonly property bool active: shown || rd > 0
    property real rd: 0                 // how much of the drawing is there
    signal done()                       // something was picked: put the cockpit away

    onShownChanged: {
        if (shown) { Sys.watch(); Storage.refresh(); now = Date.now(); shrink.stop(); fade.stop(); page.opacity = 1; grow.start() }
        else { Sys.unwatch(); grow.stop(); fade.start(); shrink.start() }
    }

    property double now: Date.now()
    readonly property var bat: Sys.battery
    readonly property var batteryNow: ({
        present: !!bat && bat.isPresent, level: bat ? bat.percentage : 0,
        charging: !!bat && bat.state === UPowerDeviceState.Charging, full: !!bat && bat.state === UPowerDeviceState.FullyCharged,
        toEmpty: bat ? bat.timeToEmpty : 0, toFull: bat ? bat.timeToFull : 0
    })
    readonly property var allCards: C.cards(Orca.groups, now)
    readonly property var info: ({
        time: ((Settings.module("bar") || {}).options || {}).clock24h ? Qt.formatDateTime(clock.date, "HH:mm") : Qt.formatDateTime(clock.date, "h:mm AP").split(" ")[0],
        day: Qt.formatDateTime(clock.date, "dddd d MMMM"),
        hour: C.hour(clock.date.getHours()),
        battery: C.battery(batteryNow), memory: C.memory(Sys.mem), disk: C.disk(Storage.worst),
        cards: allCards.length ? allCards.slice(0, 4) : [{ name: "No agents", state: "none", text: "Open Orca to start one", handle: "", waiting: 0 }],
        more: Math.max(0, allCards.length - 4),
        say: C.say({ cards: allCards, asks: Agents.pending.length ? Agents.pending[0].agent : "", battery: batteryNow, disk: Storage.worst, diskLevel: Storage.level, quests: Hunter.view.left, voice: Theme.shape }),
        apps: C.apps(DesktopEntries.applications.values), launch: root.launch, pick: root.pick
    })

    function launch(app) {
        done()
        Bus.send("shape", "opening", app.label)
        app.entry.execute()
    }
    function pick(card) {   // an agent: go to it. No agents: open Orca.
        if (card.handle) { done(); Orca.focus(card.handle); return }
        const orca = info.apps.find(a => a.label === "Orca")
        if (orca) launch(orca); else done()
    }

    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.shown }
    Image { id: map; source: Worlds.url("depth"); visible: false; asynchronous: true }

    Rectangle { anchors.fill: parent; color: Theme.ground; opacity: root.rd; visible: !drawing.visible }
    ShaderEffect {
        id: drawing
        anchors.fill: parent
        visible: map.status === Image.Ready && status !== ShaderEffect.Error
        property var map: map
        property real rd: root.rd
        property size size: Qt.size(width, height)
        property color ground: Theme.ground
        property color drawing: Theme.drawing
        property real asp: map.implicitHeight > 0 ? map.implicitWidth / map.implicitHeight : 1.6
        property real light: Theme.ground.hslLightness > 0.5 ? 1 : 0
        fragmentShader: "shaders/drawing.frag.qsb"
    }
    MouseArea { anchors.fill: parent; onClicked: root.done() }

    Item {   // laid out in the mockup's pixels (1440 x 900) and scaled to the screen
        id: page
        readonly property real u: Math.min(root.width / 1440, root.height / 900) || 1
        width: root.width / u
        height: root.height / u
        scale: u
        transformOrigin: Item.TopLeft
        Loader {
            anchors.fill: parent
            sourceComponent: Theme.cockpit === "dial" ? dial : Theme.cockpit === "banners" ? banners : strokes
        }
        AppsRow { info: root.info; on: root.shown }
    }
    Component { id: dial; Dial { info: root.info; on: root.shown } }
    Component { id: strokes; Strokes { info: root.info; on: root.shown } }
    Component { id: banners; Banners { info: root.info; on: root.shown } }

    NumberAnimation { id: grow; target: root; property: "rd"; to: 1; duration: Theme.motion.stamp; easing.type: Easing.OutExpo }
    NumberAnimation { id: shrink; target: root; property: "rd"; to: 0; duration: Theme.motion.snap; easing.type: Easing.InOutQuad }
    NumberAnimation { id: fade; target: page; property: "opacity"; to: 0; duration: Theme.motion.fade }
}
