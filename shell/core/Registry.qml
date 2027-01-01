pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "js/settings.js" as S

// Knows which modules exist (modules.json + each module.json) and what state each is in.
Singleton {
    id: reg

    readonly property string root: Quickshell.shellDir
    property var manifests: []
    property var status: ({})      // id -> { state: off|loading|ready|failed, error }
    property var hosts: ({})       // id -> ModuleHost, for IPC reload

    function manifest(id) {
        for (let i = 0; i < manifests.length; i++) if (manifests[i].id === id) return manifests[i]
        return null
    }

    function setStatus(id, state, error) {
        const next = Object.assign({}, status)
        next[id] = { state: state, error: error || "" }
        status = next
        if (state === "failed") Log.error(id, "failed: " + error)
        else Log.info(id, state)
    }

    function register(id, host) { hosts[id] = host }
    function unregister(id, host) { if (hosts[id] === host) delete hosts[id] }

    Component { id: reader; FileView { blockLoading: true; printErrors: false } }

    // -> { ok, value, error }; never throws.
    function readJson(path) {
        const fv = reader.createObject(reg, { path: path })
        try {
            const text = fv.text()
            if (!text) return { ok: false, value: undefined, error: path + " missing or empty" }
            return { ok: true, value: JSON.parse(text), error: "" }
        } catch (e) {
            return { ok: false, value: undefined, error: path + ": " + e.message }
        } finally {
            fv.destroy()
        }
    }

    function load() {
        const list = readJson(root + "/modules.json")
        if (!list.ok || !Array.isArray(list.value)) {
            Log.error("core", "modules.json unreadable, no modules loaded: " + list.error)
            manifests = []
            return
        }
        const found = []
        list.value.forEach(id => {
            const r = readJson(root + "/modules/" + id + "/module.json")
            let errs = r.ok ? S.validateManifest(r.value) : [r.error]
            if (r.ok && r.value.id !== id) errs.push("id " + r.value.id + " != folder " + id)
            if (errs.length) setStatus(id, "failed", errs.join("; "))
            else found.push(r.value)
        })
        manifests = found
    }

    Component.onCompleted: load()
}
