pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.core
import qs.services.storage
import qs.services.sys
import "../../services/storage/storage.js" as H

// How the computer is doing. It reads nothing while the page is not on screen.
Item {
    id: page
    required property var menu           // the MenuView: naming its type here would be a circle
    readonly property bool watching: menu.active && visible
    property bool counted: false
    property var cpus: []                // the last minutes, one point every two seconds
    property var mems: []
    readonly property real mem: Sys.mem.total ? Sys.mem.used / Sys.mem.total : 0
    readonly property var bat: Sys.battery
    readonly property bool hasBat: !!bat && bat.ready && bat.isLaptopBattery
    function watch() {
        if (watching === counted) return
        counted = watching
        if (watching) { cpus = []; mems = []; Sys.watch(); Storage.refresh() } else Sys.unwatch()
    }
    onWatchingChanged: watch()
    Component.onCompleted: watch()
    Component.onDestruction: if (counted) Sys.unwatch()
    Connections { target: Sys; enabled: page.watching; function onMemChanged() { page.cpus = page.cpus.concat([Sys.cpu]).slice(-60); page.mems = page.mems.concat([page.mem]).slice(-60) } }

    Row {
        spacing: 12
        Repeater {
            model: [
                { name: "Processor", value: Sys.cpu, label: Math.round(Sys.cpu * 100) + "%", sub: Sys.temp !== null ? Math.round(Sys.temp) + " °C" : "" },
                { name: "Memory", value: page.mem, label: Math.round(page.mem * 100) + "%", sub: H.human(Sys.mem.used * 1024) + " of " + H.human(Sys.mem.total * 1024) },
                { name: "Fullest disk", value: Storage.worst ? Storage.worst.pct : 0, label: Storage.worst ? Math.round(Storage.worst.pct * 100) + "%" : "", sub: Storage.worst ? H.human(Storage.worst.avail) + " free" : "" },
                { name: page.hasBat ? "Battery" : "Power", value: page.hasBat ? page.bat.percentage : 1, label: page.hasBat ? Math.round(page.bat.percentage * 100) + "%" : "", sub: !page.hasBat ? "On mains power" : page.bat.state === UPowerDeviceState.Discharging ? "On battery" : "Plugged in", calm: true }
            ]
            Card {
                id: dial
                required property var modelData
                width: 205; height: 192
                title: modelData.name
                Gauge { anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: -4 } width: 108; height: 108; thickness: 8; value: dial.modelData.value; warn: dial.modelData.calm ? 2 : .85; crit: dial.modelData.calm ? 2 : .95; label: dial.modelData.label }
                Words { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } text: dial.modelData.sub; font.pixelSize: 14; opacity: .8 }
            }
        }
    }
    Card {
        y: 204; width: 422; height: 192
        title: "Since you opened this"
        Canvas {
            id: graph
            width: parent.width; height: 96
            readonly property var points: [page.cpus, page.mems]
            readonly property var inks: [Theme.hot, Theme.paper]
            onPointsChanged: requestPaint()
            onInksChanged: requestPaint()
            onPaint: {
                const g = getContext("2d"); g.reset(); g.lineWidth = 2; g.lineJoin = "round"
                points.forEach((list, i) => {
                    if (list.length < 2) return
                    g.strokeStyle = inks[i]; g.globalAlpha = i ? .55 : 1; g.beginPath()
                    list.forEach((v, n) => { const x = width - (list.length - 1 - n) * width / 59, y = 2 + (1 - v) * (height - 4); if (n) g.lineTo(x, y); else g.moveTo(x, y) })
                    g.stroke()
                })
            }
        }
        Row {
            anchors.bottom: parent.bottom; spacing: 8
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 14; height: 3; radius: 1.5; color: Theme.hot }
            Words { text: "Processor"; font.pixelSize: 14 }
            Item { width: 6; height: 1 }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 14; height: 3; radius: 1.5; color: Theme.paper; opacity: .55 }
            Words { text: "Memory"; font.pixelSize: 14 }
        }
        Words { anchors { bottom: parent.bottom; right: parent.right } text: "Down " + H.human(Sys.netRx) + "/s, up " + H.human(Sys.netTx) + "/s"; font.pixelSize: 14; opacity: .8 }
    }
    Card {
        x: 434; y: 204; width: 422; height: 192
        title: "Disks"
        Column {
            width: parent.width
            spacing: 6
            Repeater {
                model: Storage.disks.slice(0, 3)
                Item {
                    id: disk
                    required property var modelData
                    width: parent.width; height: 26
                    Words { width: 90; elide: Text.ElideRight; text: disk.modelData.mount.split("/").pop() || "System"; font.pixelSize: 15 }
                    Rectangle { x: 96; y: 9; width: 170; height: 5; radius: 2.5; color: Qt.alpha(Theme.paper, .16) }
                    Rectangle { x: 96; y: 9; width: Math.max(5, 170 * Math.min(1, disk.modelData.pct)); height: 5; radius: 2.5; color: disk.modelData.pct >= Storage.critAt ? Theme.you : disk.modelData.pct >= Storage.warnAt ? Theme.amber : Theme.paper }
                    Words { anchors.right: parent.right; text: H.human(disk.modelData.avail) + " free"; font.pixelSize: 14; opacity: .8 }
                }
            }
        }
        Row {
            anchors { bottom: parent.bottom; left: parent.left }
            spacing: 6
            Repeater {
                model: [["Free up space", "storehouse"], ["Everything", "telemetry"], ["Phone", "phone"]]
                Btn { required property var modelData; height: 34; size: 15; text: modelData[0]; onClicked: page.menu.act({ kind: "panel", target: modelData[1], action: "toggle", label: modelData[0] }) }
            }
        }
    }
}
