pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "phone.js" as P

// Phone link (spec 8) over the KDE Connect daemon. Phone notifications, SMS and calls arrive as
// ordinary notifications (kdeconnectd posts them), so they flow into the ravens and the Ledger.
Singleton {
    id: root

    readonly property var opts: (Settings.module("phone") || { options: {} }).options
    property var devices: []
    property bool available: false
    property double lastSeen: 0
    property bool away: false
    // KDE Connect not installed (before patch 08): stop polling after the first failed start.
    property bool missing: false
    property bool tried: false
    readonly property var device: devices.length ? devices[0] : null

    function refresh() {
        if (list.running || missing) return
        if (tried && !available) { missing = true; return }  // the last run never started
        tried = true
        available = false
        list.running = true
    }
    function cli(args) { if (device) Quickshell.execDetached([Paths.kdeconnect, "-d", device.id].concat(args)) }
    function share(path) { cli(["--share", path]) }
    function ring() { cli(["--ring"]) }
    function ping(msg) { cli(["--ping-msg", msg || "From the cockpit"]) }
    function mirror() { Quickshell.execDetached(["scrcpy", "--window-title", "Phone"]) }
    function shareText(t) { cli(["--share-text", t]) }

    Process {
        id: list
        command: [Paths.kdeconnect, "-a", "--id-name-only"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.devices = P.devices(text)
                root.available = true
                if (root.devices.length) root.lastSeen = Date.now()
                root.away = P.away(root.lastSeen, Date.now(), (root.opts.awaySeconds || 30) * 1000)
            }
        }
    }

    // rule-exception: R4 lock-when-away presence check, only while that option is on
    Timer { interval: 10000; repeat: true; running: !root.missing && (root.opts.lockWhenAway === true || root.opts.unlockNear === true); onTriggered: root.refresh() }
    Component.onCompleted: refresh()
}
