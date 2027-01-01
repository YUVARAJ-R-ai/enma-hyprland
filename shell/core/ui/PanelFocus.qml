pragma Singleton
import QtQuick
import Quickshell

// Which panel is open (one at a time), and the invisible sheet under it that catches a click anywhere else.
// Not HyprlandFocusGrab: when one panel opened as another closed, the ending grab gave the keyboard back to the app and
// Esc did nothing, or it closed the new panel again.
Singleton {
    id: root

    property var panel: null
    function opened(p) { const last = panel; panel = p; sheet.active = true; if (last && last !== p) last.open = false }
    function closed(p) { if (panel === p) panel = null }

    LazyLoader { id: sheet; source: Qt.resolvedUrl("Elsewhere.qml") }   // by name: tests without a display can't load windows
}
