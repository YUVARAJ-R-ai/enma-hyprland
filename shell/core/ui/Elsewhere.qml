import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// The sheet under an open panel, on every screen: a click on it closes the panel.
Variants {
    model: Quickshell.screens
    PanelWindow {
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: PanelFocus.panel !== null && !PanelFocus.panel.keep   // a kept panel fills the screen itself
        WlrLayershell.layer: WlrLayer.Top                              // shortcut: under fullscreen apps too, where only Esc closes
        WlrLayershell.namespace: "os-rise-elsewhere"
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: if (PanelFocus.panel) PanelFocus.panel.open = false }
    }
}
