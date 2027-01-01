pragma Singleton
import QtQuick
import Quickshell
import "../../core"
import "web.js" as W

// Opens the places of the dock (web.js). Lens: choose a part of the screen, and Google says what it is (lens.py).
Singleton {
    function open(id, q) {
        const cmd = id === "lens" ? [Paths.python, Paths.services + "/web/lens.py", Paths.chrome, String(Theme.ground), String(Theme.paper)] : W.command(id, q, Paths.chrome)
        if (cmd) Quickshell.execDetached(cmd)
    }
}
