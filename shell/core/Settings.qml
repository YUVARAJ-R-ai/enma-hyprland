pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "js/settings.js" as S

// Live settings: manifest defaults < defaults.json (Nix) < settings.json (menu/user).
// A bad settings.json never stops the cockpit and is never overwritten until a save.
Singleton {
    id: root

    readonly property string path: Quickshell.env("OS_RISE_SETTINGS")
        || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/os-rise/settings.json")
    readonly property string dir: path.substring(0, path.lastIndexOf("/"))

    property var user: null              // raw parsed settings.json (what the menu edits)
    property string parseError: ""
    // False until settings.json was read once (or found missing): hosts wait, so a module the
    // file disables (or safeMode) never loads at startup.
    property bool ready: false
    property var nixDefaults: ({})
    // In-memory overrides from IPC; never written to disk.
    property var session: ({ safe: null, enabled: {} })

    readonly property var resolved: {
        let layer = user
        const safe = session.safe !== null ? session.safe : (Quickshell.env("OS_RISE_SAFE") === "1" ? true : null)
        if (safe !== null) {
            const base = (user && typeof user === "object" && !Array.isArray(user)) ? user : {}
            layer = Object.assign({}, base, { safeMode: safe })
        }
        const r = S.resolve(Registry.manifests, nixDefaults, layer)
        if (parseError) r.errors.unshift(parseError)
        return r
    }
    readonly property bool safeMode: resolved.safeMode

    signal changed()
    onResolvedChanged: {
        resolved.errors.forEach(e => Log.warn("settings", e))
        changed()
    }

    // -> { enabled, variant, options } or null for an unknown module.
    function module(id) {
        const m = resolved.modules[id]
        if (!m) return null
        const enabled = (id in session.enabled) ? session.enabled[id] : m.enabled
        return { enabled: enabled, variant: m.variant, options: m.options }
    }

    // Refuses (returns false) while settings.json is broken: saving would replace the owner's
    // hand edits with one menu key.
    function save(next) {
        if (parseError) {
            Log.warn("settings", "not saving: settings.json is broken; fix it first")
            return false
        }
        user = next
        file.setText(S.serialize(next))   // atomicWrites: temp file + rename, no partial reads
        return true
    }

    function put(id, key, value) { return save(S.setOption(user, id, key, value)) }
    function setSessionEnabled(id, on) {
        const e = Object.assign({}, session.enabled)
        e[id] = on
        session = { safe: session.safe, enabled: e }
    }
    function setSafe(on) { session = { safe: on, enabled: {} } }

    function parse(text) {
        try {
            user = JSON.parse(text)
            parseError = ""
        } catch (e) {
            user = null
            parseError = "settings.json is not valid JSON (" + e.message + "); using defaults"
        }
    }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { root.parse(text()); root.ready = true }
        onLoadFailed: { root.user = null; root.parseError = ""; root.ready = true }   // missing file: defaults
    }

    FileView {
        id: defaultsFile
        path: Registry.root + "/defaults.json"
        blockLoading: true
        printErrors: false
    }

    // The watcher needs the folder to exist, or a file created later is never seen.
    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onRunningChanged: if (!running) file.reload()
    }

    Component.onCompleted: {
        try {
            const t = defaultsFile.text()
            if (t) nixDefaults = JSON.parse(t)
        } catch (e) {
            Log.error("settings", "defaults.json invalid, ignored: " + e.message)
        }
        mkdir.running = true
    }
}
