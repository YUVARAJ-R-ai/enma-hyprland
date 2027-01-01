import QtQuick
import qs.core

// Variant "table": the tilted map table.
WarWindow {
    readonly property var wopts: (Settings.module("wartable") || { options: {} }).options
    tilt: wopts.tilt === undefined ? 38 : wopts.tilt
}
