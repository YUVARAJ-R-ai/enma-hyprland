pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Bluetooth for the cockpit (spec 7.3): paired devices, power, one-press buds.
// Quickshell's Bluetooth types don't resolve in qmllint, so the disable lives only in this file.
// qmllint disable unresolved-type missing-property
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool present: adapter !== null
    readonly property bool enabled: adapter ? adapter.enabled : false
    readonly property var paired: adapter ? adapter.devices.values.filter(d => d.paired) : []
    signal connected(string address)

    function setEnabled(on) { if (adapter) adapter.enabled = on }
    function find(address) {
        const a = String(address || "").toLowerCase()
        return a ? Bluetooth.devices.values.find(d => d.address.toLowerCase() === a) || null : null
    }
    function toggle(device) { if (device) { if (device.connected) device.disconnect(); else device.connect() } }
    // Connects the device; `connected(address)` fires once it is up.
    function connectAddress(address) {
        const d = find(address)
        if (!d) return false
        if (d.connected) { connected(d.address); return true }
        watch.target = d
        d.connect()
        return true
    }

    Connections {
        id: watch
        target: null
        function onConnectedChanged() {
            if (watch.target && watch.target.connected) { root.connected(watch.target.address); watch.target = null }
        }
    }
}
