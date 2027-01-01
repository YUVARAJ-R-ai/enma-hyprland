pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core
import qs.services.notifs
import qs.services.flightlog
import qs.services.bt
import qs.services.light
import qs.services.audio
import qs.services.media
import "../../core/js/power.js" as P
import "../../services/quick/quick.js" as Q

// Quick settings (spec 5.4A): one press sets Wi-Fi, DND, audio output and agent
// behaviour. Individual toggles sit one level down. `run` is the only way out to the system.
Item {
    id: root

    readonly property string moduleId: "quick"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    property bool dryRun: false          // tests: report commands through `ran`, run nothing
    signal ran(var cmd)
    property string current: ""
    property var networks: []
    readonly property real light: Light.value
    property string confirm: ""          // power action waiting for its second press
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var cards: [{ id: "lecture", name: "Lecture", glyph: "学" }, { id: "forge", name: "Forge", glyph: "作" },
                                  { id: "leisure", name: "Leisure", glyph: "遊" }, { id: "nightwatch", name: "Night watch", glyph: "夜" }]

    function run(cmd) { ran(cmd); if (!dryRun) Quickshell.execDetached(cmd) }
    function apply(name) {
        const l = Q.loadout(opts, name)
        run([Paths.nmcli, "radio", "wifi", l.wifi ? "on" : "off"])
        Notifs.dnd = l.dnd
        Notifs.agentMode = l.agents
        if (l.audio) setSink(l.audio)
        current = name
        FlightLog.log("system", "Loadout: " + name, {})
    }
    function setSink(match) {
        const m = String(match).toLowerCase()
        const n = sinks.find(s => (s.description + " " + s.name + " " + s.nickname).toLowerCase().indexOf(m) !== -1)
        if (n) Pipewire.preferredDefaultAudioSink = n
        return !!n
    }
    // Cached list at once, then a background rescan (spec 7.2).
    function scanWifi() {
        if (wifi.running) return
        wifi.rescan = false
        wifi.command = [Paths.nmcli, "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no"]
        wifi.running = true
    }
    // Saved and open networks connect at once; a new locked one asks for its password first.
    property var known: []
    property alias passwordField: pass   // tests
    property string asking: ""           // the network whose password is being typed
    property string joining: ""
    property string wifiNote: ""
    function pick(net) {
        if (net.active || joining) return
        asking = ""; wifiNote = ""
        if (known.indexOf(net.ssid) >= 0 || !net.secure) connectWifi(net.ssid, "")
        else if (net.login) { wifiNote = net.ssid + " also needs a user name. Fill both in once in the window that opens."; run(["nm-connection-editor", "--create", "--type=802-11-wireless"]) }
        else asking = net.ssid
    }
    function connectWifi(ssid, password) {
        if (join.running) return
        wifiNote = ""; joining = ssid
        join.password = password
        join.command = [Paths.nmcli, "--wait", "45"].concat(password ? ["--ask"] : [], ["dev", "wifi", "connect", ssid])
        join.running = true
    }
    // The password goes in on stdin: other programs can read command lines.
    Process {
        id: join
        property string password: ""
        stdinEnabled: true
        stderr: StdioCollector { id: joinErr }
        onStarted: { if (password) write(password + "\n"); password = ""; stdinEnabled = false }
        onExited: code => {
            const e = Q.wifiError(joinErr.text, code), ssid = root.joining
            stdinEnabled = true
            root.joining = ""
            root.asking = e && e.password ? ssid : ""
            root.wifiNote = !e ? "Connected to " + ssid + "." : e.password && !triedPassword ? "" : e.text
            root.scanWifi()
        }
        property bool triedPassword: false
        onRunningChanged: if (running) triedPassword = command.indexOf("--ask") >= 0
    }
    Process {
        id: savedList
        command: [Paths.nmcli, "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector { onStreamFinished: root.known = Q.saved(text) }
    }
    function buds() { return Bt.connectAddress(opts.budsAddress) }
    function power(action) {
        if (P.ASK_FIRST.indexOf(action) >= 0 && confirm !== action) { confirm = action; return "confirm" }
        confirm = ""
        if (action === "lock" && (Registry.status.gate || {}).state === "ready" && !dryRun) { Bus.send("gate", "lock"); return "done" }
        if (P.COMMANDS[action]) run(P.COMMANDS[action])
        return "done"
    }
    function refresh() { wifiNote = ""; asking = ""; savedList.running = true; scanWifi(); Light.read() }

    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    Connections {   // buds: once connected, make them the audio output
        target: Bt
        function onConnected(address) { if (address.toLowerCase() === String(root.opts.budsAddress || "").toLowerCase()) root.setSink(address.replace(/:/g, "_")) }
    }

    Process {
        id: wifi
        property bool rescan: false
        stdout: StdioCollector {
            onStreamFinished: {
                const list = Q.wifi(text)
                if (list.length || !wifi.rescan) root.networks = list
                if (!wifi.rescan) {   // second pass: a real scan, in the background
                    wifi.rescan = true
                    wifi.command = [Paths.nmcli, "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "yes"]
                    wifi.running = true
                }
            }
        }
    }

    Frame { anchors.fill: parent; accent: Theme.you }

    implicitHeight: col.implicitHeight + 50

    Flickable {
        anchors { fill: parent; margins: 25 }
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: parent.width
            spacing: 14

            PanelTitle { width: col.width; glyph: "構"; text: "Quick settings" }
            Row {
                spacing: 8
                Repeater {
                    model: root.cards
                    Plate {
                        id: card
                        required property var modelData
                        readonly property bool on: root.current === modelData.id
                        width: (col.width - 24) / 4
                        height: 96
                        color: on ? Theme.hot : hov.containsMouse ? Qt.alpha(Theme.you, 0.22) : Qt.alpha(Theme.paper, 0.08)
                        border.color: on || hov.containsMouse ? Theme.you : Qt.alpha(Theme.paper, 0.14)
                        scale: hov.pressed ? 0.96 : 1
                        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 10; text: card.modelData.glyph; font.family: Theme.fontKanji; font.weight: Font.Bold; font.pixelSize: 32; color: card.on ? Theme.hotFg : Theme.paper }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; y: 62; text: card.modelData.name; font.pixelSize: 15; color: card.on ? Theme.hotFg : Theme.paper }
                        MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.apply(card.modelData.id) }
                    }
                }
            }

            Rectangle { width: col.width; height: 1; color: Theme.line }
            Row {
                spacing: 10
                Label { text: "Wi-Fi"; width: 100; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 17; color: Theme.paper }
                Chip { text: "On"; onClicked: root.run([Paths.nmcli, "radio", "wifi", "on"]) }
                Chip { text: "Off"; onClicked: root.run([Paths.nmcli, "radio", "wifi", "off"]) }
                Chip { text: "Rescan"; onClicked: root.scanWifi() }
            }
            Column {
                width: col.width
                visible: root.networks.length > 0
                spacing: 2
                Repeater {
                    model: root.networks.slice(0, 6)
                    Item {
                        id: net
                        required property var modelData
                        width: col.width
                        height: 32
                        Label { text: (net.modelData.active ? "●  " : "") + net.modelData.ssid; color: net.modelData.active ? Theme.you : Theme.paper }
                        Label { anchors.right: parent.right; text: root.joining === net.modelData.ssid ? "connecting…" : net.modelData.signal + "%" + (net.modelData.secure ? "  locked" : ""); font.pixelSize: 15; color: Theme.muted }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pick(net.modelData) }
                    }
                }
            }

            Label { visible: text !== ""; width: col.width; wrapMode: Text.Wrap; text: root.wifiNote; color: Theme.muted }
            Plate {   // not inside the list: a new scan rebuilds that, and would take half a password with it
                visible: root.asking !== ""
                width: col.width; height: 40
                border { width: 1; color: pass.activeFocus ? Theme.you : Qt.alpha(Theme.paper, 0.16) }
                TextInput {
                    id: pass
                    readonly property string net: root.asking
                    onNetChanged: { text = ""; if (net) forceActiveFocus(); else root.forceActiveFocus() }   // Esc keeps working
                    anchors { fill: parent; leftMargin: 14; rightMargin: 110 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    maximumLength: 64
                    echoMode: TextInput.Password
                    font { family: Theme.fontRead; pixelSize: 16 }
                    color: Theme.paper; selectionColor: Theme.hot; selectedTextColor: Theme.hotFg
                    Accessible.name: "Password for " + net
                    onAccepted: if (text) { root.connectWifi(net, text); text = "" }
                    Label { visible: !pass.text; anchors.verticalCenter: parent.verticalCenter; text: "Password for " + pass.net + ", then Enter"; color: Theme.muted }
                }
                Chip { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } text: root.joining ? "…" : "Connect"; onClicked: pass.accepted() }
            }

            Rectangle { width: col.width; height: 1; color: Theme.line }
            Row {
                spacing: 10
                Label { text: "Bluetooth"; width: 100; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 17; color: Theme.paper }
                Toggle { visible: Bt.present; checked: Bt.enabled; onToggled: v => Bt.setEnabled(v) }
                Chip { visible: (root.opts.budsAddress || "") !== ""; text: "Connect buds"; onClicked: root.buds() }
            }
            Column {
                width: col.width
                visible: Bt.paired.length > 0
                spacing: 2
                Repeater {
                    model: Bt.paired
                    Item {
                        id: dev
                        required property var modelData
                        width: col.width
                        height: 32
                        Label { text: (dev.modelData.connected ? "●  " : "") + dev.modelData.name; color: dev.modelData.connected ? Theme.you : Theme.paper }
                        Label { anchors.right: parent.right; visible: dev.modelData.batteryAvailable; text: Math.round(dev.modelData.battery * 100) + "%"; font.pixelSize: 15; color: Theme.muted }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Bt.toggle(dev.modelData) }
                    }
                }
            }

            Rectangle { width: col.width; height: 1; color: Theme.line }
            Row {
                spacing: 10
                Label { text: "Volume"; width: 100; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 17; color: Theme.paper }
                Slider {
                    width: col.width - 112
                    anchors.verticalCenter: parent.verticalCenter
                    value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                    onMoved: v => { if (root.sink && root.sink.audio) root.sink.audio.volume = v }
                }
            }
            Flow {
                width: col.width
                spacing: 6
                Repeater {
                    model: root.sinks
                    Chip { required property var modelData; text: Audio.label(modelData); width: Math.min(implicitWidth, col.width); active: root.sink === modelData; onClicked: Pipewire.preferredDefaultAudioSink = modelData }
                }
            }
            Row {
                spacing: 10
                Label { text: "Brightness"; width: 100; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 17; color: Theme.paper }
                Slider { width: col.width - 112; anchors.verticalCenter: parent.verticalCenter; value: Math.max(0, root.light); onMoved: v => { if (!root.dryRun) Light.set(v) } }
            }

            Rectangle { width: col.width; height: 1; color: Theme.line; visible: Media.present }
            Row {
                visible: Media.present
                spacing: 8
                Label { width: col.width - 160; elide: Text.ElideRight; text: Media.title + (Media.artist ? " — " + Media.artist : ""); color: Theme.paper; anchors.verticalCenter: parent.verticalCenter }
                Chip { text: "‹"; onClicked: Media.previous() }
                Chip { text: Media.playing ? "❚❚" : "▶"; onClicked: Media.toggle() }
                Chip { text: "›"; onClicked: Media.next() }
            }

            Rectangle { width: col.width; height: 1; color: Theme.line }
            Flow {
                width: col.width
                spacing: 6
                Repeater {
                    model: P.ITEMS
                    Chip {
                        required property var modelData
                        text: root.confirm === modelData[0] ? modelData[1] + "?" : modelData[1]
                        active: root.confirm === modelData[0]
                        onClicked: root.power(modelData[0])
                    }
                }
            }
        }
    }
}
