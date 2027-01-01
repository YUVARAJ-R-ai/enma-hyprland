import QtQuick
import Quickshell.Widgets
import ".."

// An app's icon, drawn in the world's colours unless the owner prefers the real ones (Settings, Apps and search).
IconImage {
    id: icon
    readonly property bool tinted: (Settings.module("cmdline") || { options: {} }).options.tintIcons !== false
    asynchronous: true
    layer.enabled: tinted && visible     // drawn once and kept: nothing runs while it is only shown
    layer.smooth: true
    layer.effect: ShaderEffect {
        readonly property color mid: Theme.hot
        readonly property color low: Qt.tint(mid, Qt.rgba(0, 0, 0, 0.62))
        readonly property color high: Qt.tint(mid, Qt.rgba(1, 0.98, 0.94, 0.86))
        fragmentShader: "shaders/tint.frag.qsb"
    }
}
