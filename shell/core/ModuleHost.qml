import QtQuick
import Quickshell

// Loads one module variant in isolation. A failure is logged and reported, never fatal.
// Preloaded modules are created at startup; others only after request().
Scope {
    id: host

    required property string moduleId
    property bool requested: false
    property var instance: null
    property int loads: 0            // load attempts; startup must cost exactly one
    property string applied: ""      // wanted|source last acted on

    readonly property var manifest: Registry.manifest(moduleId)
    readonly property var conf: Settings.module(moduleId)
    readonly property bool wanted: Settings.ready && !!manifest && !!conf && conf.enabled && (manifest.preload || requested)
    // A plain file URL: Quickshell only finds a module's sibling types (Abort.qml -> AbortContent.qml)
    // in folders it scanned at start, and modules load later. Modules reach core and services through
    // `import qs.core` / `qs.services.<id>` so they share the shell's singletons (os-rise-check R1).
    readonly property string source: (manifest && conf)
        ? "file://" + Registry.root + "/modules/" + moduleId + "/" + manifest.variants[conf.variant] : ""

    onWantedChanged: sync(false)
    onSourceChanged: sync(false)
    Component.onCompleted: { Registry.register(moduleId, host); sync(false) }
    Component.onDestruction: { unload(); Registry.unregister(moduleId, host) }

    function request() { requested = true }
    function release() { requested = false }

    function unload() {
        if (instance) { instance.destroy(); instance = null }
    }

    // A window dies with the screen it is on and never comes back by itself, so make it again on a screen that is left.
    // Only modules that are one window: the lock and the wallpaper look after their screens themselves.
    property string home: ""             // the screen the window was made on
    property bool lost: false
    Connections {
        target: Quickshell
        function onScreensChanged() {
            const names = Quickshell.screens.map(s => s.name)
            if (host.instance && host.instance.screen !== undefined && host.home && names.indexOf(host.home) < 0) host.lost = true
            if (host.lost && names.length) remake.restart()
        }
    }
    Timer { id: remake; interval: 400; onTriggered: if (host.lost && Quickshell.screens.length) { host.lost = false; host.unload(); Qt.callLater(host.sync, true) } }   // screens come and go in twos and threes; the old window first gives its keys back

    // force=false skips when nothing that matters changed (avoids duplicate loads at startup).
    function sync(force) {
        const key = wanted + "|" + source
        if (!force && key === applied) return
        applied = key
        unload()
        if (!manifest) return            // invalid manifests are reported by Registry
        if (!wanted) { Registry.setStatus(moduleId, "off", ""); return }
        Registry.setStatus(moduleId, "loading", "")
        loads++
        const c = Qt.createComponent(source)
        if (c.status !== Component.Ready) {
            Registry.setStatus(moduleId, "failed", c.errorString().trim())
            return
        }
        const obj = c.createObject(host)
        if (!obj) {
            Registry.setStatus(moduleId, "failed", "could not create: " + c.errorString().trim())
            return
        }
        instance = obj
        home = Quickshell.screens.length ? Quickshell.screens[0].name : ""
        Registry.setStatus(moduleId, "ready", "")
    }
}
