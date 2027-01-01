import QtQuick
import Quickshell.Hyprland

// A cockpit key, bound in Hyprland as `bind = MODS, KEY, global, os-rise:<name>` (no process per
// press). qmllint can't resolve GlobalShortcut's base type, so the disable stays inside this file.
Item {
    id: s

    property string name: ""
    property string description: ""
    signal pressed()
    signal released()

    // qmllint disable
    GlobalShortcut {
        appid: "os-rise"
        name: s.name
        description: s.description
        onPressed: s.pressed()
        onReleased: s.released()
    }
    // qmllint enable
}
