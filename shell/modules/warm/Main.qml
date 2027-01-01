import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "warm.js" as W

// Starts the chosen apps without a window a few seconds after login, so opening them only has to show one.
// It never closes anything. An app that is already running just ignores the second start.
Scope {
    id: root

    readonly property string moduleId: "warm"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    property bool dryRun: !Paths.inHyprland
    signal ran(var cmd)

    function start() {
        mem.reload()
        const list = W.commands(opts, mem.text())
        if (!list.length && (opts.files || opts.chrome)) Log.info(moduleId, "nothing started: under 3 GB of memory available")
        list.forEach(cmd => {
            ran(cmd)
            // Not installed: nothing happens.
            if (!dryRun) Quickshell.execDetached(["sh", "-c", 'command -v "$1" >/dev/null && exec "$@" >/dev/null 2>&1', "sh"].concat(cmd))
        })
    }

    FileView { id: mem; path: "/proc/meminfo"; blockLoading: true }
    Timer { interval: 6000; running: true; onTriggered: root.start() }   // once, after the login rush
}
