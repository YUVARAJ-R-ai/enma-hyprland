pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services.sys
import "../../services/storage/storage.js" as S

// Telemetry (spec 5.9): real numbers only. CPU, RAM, battery (health and draw), temperature,
// network, running containers, and the owner's IoT nodes while they're online. Reads only while
// open; the IoT listener runs only while open.
Item {
    id: root

    readonly property string moduleId: "telemetry"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property var bat: Sys.battery
    property var containers: []
    property var nodes: ({})
    readonly property string iotFile: Paths.runtime + "/iot.json"
    property bool listening: false

    function opened() {
        Sys.watch()
        if (opts.docker !== false && !docker.running) docker.running = true
        if (opts.iot !== false) { listening = true; iot.running = true }
    }
    function closed() { Sys.unwatch(); listening = false; iot.running = false }
    function rate(b) { return S.human(b) + "/s" }

    Process { id: docker; command: ["docker", "ps", "--format", "{{.Names}}"]; stdout: StdioCollector { onStreamFinished: root.containers = text.split("\n").filter(l => l) } }
    Process { id: iot; command: [Paths.python, Paths.services + "/iot/iot-listen.py", "--out", root.iotFile] }
    FileView {
        path: root.iotFile
        watchChanges: root.listening
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.nodes = JSON.parse(text()).nodes || {} } catch (e) {} }
    }

    implicitHeight: body.implicitHeight + 48

    Frame { anchors.fill: parent; accent: Theme.agent }

    Column {
        id: body
        x: 26; y: 22
        width: parent.width - 52
        spacing: 16
        PanelTitle { width: parent.width; glyph: "計"; text: "System"; accent: Theme.agent }
        Row {
            spacing: 22
            bottomPadding: 46
            Gauge { width: 94; height: 94; value: Sys.cpu; warn: 0.8; crit: 0.95; label: Math.round(Sys.cpu * 100) + "%"; caption: "CPU" }
            Gauge { width: 94; height: 94; value: Sys.mem.total ? Sys.mem.used / Sys.mem.total : 0; warn: 0.85; crit: 0.95; label: Math.round(value * 100) + "%"; caption: "RAM" }
            Gauge {
                width: 94; height: 94
                value: root.bat ? root.bat.percentage : 0
                warn: 2; crit: 2
                label: root.bat ? Math.round(root.bat.percentage * 100) + "%" : "–"
                caption: root.bat && root.bat.healthSupported ? "Battery\nhealth " + Math.round(root.bat.healthPercentage) + "%" : "Battery"
            }
            Gauge { width: 94; height: 94; value: Sys.temp === null ? 0 : Sys.temp / 100; warn: 0.8; crit: 0.92; label: Sys.temp === null ? "–" : Sys.temp + "°"; caption: "Temp" }
        }
        Label { text: "Draw " + (root.bat && root.bat.changeRate ? Math.abs(root.bat.changeRate).toFixed(1) + " W" : "–") + "   ·   ↓ " + root.rate(Sys.netRx) + "   ↑ " + root.rate(Sys.netTx); color: Theme.paper }
        Rectangle { width: parent.width; height: 1; color: Theme.line }
        Label { visible: root.opts.docker !== false; text: "Containers running: " + root.containers.length + (root.containers.length ? " (" + root.containers.slice(0, 4).join(", ") + (root.containers.length > 4 ? "…" : "") + ")" : ""); width: parent.width; elide: Text.ElideRight; color: Theme.paper }
        Label { title: true; visible: root.opts.iot !== false; text: "IoT nodes"; font.pixelSize: 17; weight: 600; color: Theme.agent }
        Label { visible: root.opts.iot !== false && Object.keys(root.nodes).length === 0; text: "No nodes heard yet (UDP 4210)."; font.pixelSize: 15; color: Theme.muted }
        Repeater {
            model: Object.keys(root.nodes).sort()
            Label {
                required property string modelData
                readonly property var n: root.nodes[modelData]
                text: "◆ " + modelData + " · " + n.addr + " · " + Math.round((Date.now() - n.lastSeen) / 1000) + " s ago"
                color: Date.now() - n.lastSeen < 15000 ? Theme.agent : Theme.muted
            }
        }
    }
}
