import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Open terminals change live: the theme engine sends the world's colours and drawing to every kitty of this
// session through remote control (`listen_on unix:/tmp/kitty`, `allow_remote_control socket-only`).
// New terminals read the same file by themselves. The world module asks for it (Bus "kitty" "sync").
Scope {
    id: root

    readonly property string moduleId: "kitty"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    property bool dryRun: false
    property bool again: false
    signal ran(var cmd)

    function sync() {
        if (Settings.safeMode) return
        if (push.running) { again = true; return }
        push.command = [Paths.python, Paths.services + "/themes/os_rise_theme.py", "kitty", opts.socket || "/tmp/kitty"]
        ran(push.command)
        if (!dryRun) push.running = true
    }

    Process {
        id: push
        stderr: StdioCollector { id: complaints }
        onExited: code => {
            if (code !== 0) Log.warn("kitty", complaints.text.trim())
            if (root.again) { root.again = false; root.sync() }
        }
    }
    Connections { target: Bus; function onRequest(target, action, arg) { if (target === "kitty") root.sync() } }
}
