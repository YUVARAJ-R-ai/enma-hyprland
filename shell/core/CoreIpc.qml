import QtQuick
import Quickshell
import Quickshell.Io

// Debug controls: qs -c os-rise ipc call core <fn> [args]. Session-only, never written to disk.
IpcHandler {
    target: "core"

    function modules(): string { return JSON.stringify(Registry.status) }

    function enable(id: string): string {
        if (!Registry.manifest(id)) return "unknown module " + id
        Settings.setSessionEnabled(id, true)
        return id + " " + JSON.stringify(Registry.status[id])
    }

    function disable(id: string): string {
        if (!Registry.manifest(id)) return "unknown module " + id
        Settings.setSessionEnabled(id, false)
        return id + " " + JSON.stringify(Registry.status[id])
    }

    function reload(id: string): string {
        const h = Registry.hosts[id]
        if (!h) return "unknown module " + id
        h.sync(true)
        return id + " " + JSON.stringify(Registry.status[id])
    }

    function safe(on: bool): string {
        Settings.setSafe(on)
        return "safe mode " + (on ? "on" : "off")
    }
}
