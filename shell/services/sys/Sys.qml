pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "sys.js" as S

// Telemetry (spec 5.9): real numbers only. Polls /proc every 2 s, but only while something on
// screen shows it (watch/unwatch), so an idle cockpit reads nothing (spec 5.8.12).
Singleton {
    id: root

    property int watchers: 0
    property real cpu: 0                 // 0..1
    property var mem: ({ total: 0, used: 0, swapTotal: 0, swapUsed: 0 })
    property real netRx: 0               // bytes/s
    property real netTx: 0
    property var temp: null              // °C or null
    readonly property var battery: UPower.displayDevice
    property var _cpu: null
    property var _net: null

    function watch() { watchers++; sample() }
    function unwatch() { watchers = Math.max(0, watchers - 1) }

    function sample() {
        stat.reload(); meminfo.reload(); netdev.reload(); thermal.reload()
        const c = S.cpu(_cpu, stat.text()); _cpu = c.snap; if (c.usage !== null) cpu = c.usage
        mem = S.mem(meminfo.text())
        const n = S.net(_net, netdev.text(), Date.now()); _net = n.snap; netRx = n.rx; netTx = n.tx
        temp = S.tempC(thermal.text())
    }

    FileView { id: stat; path: "/proc/stat"; blockLoading: true; printErrors: false }
    FileView { id: meminfo; path: "/proc/meminfo"; blockLoading: true; printErrors: false }
    FileView { id: netdev; path: "/proc/net/dev"; blockLoading: true; printErrors: false }
    FileView { id: thermal; path: "/sys/class/thermal/thermal_zone0/temp"; blockLoading: true; printErrors: false }

    // rule-exception: R4 telemetry sampling, runs only while a telemetry surface is visible
    Timer { interval: 2000; repeat: true; running: root.watchers > 0; onTriggered: root.sample() }
}
