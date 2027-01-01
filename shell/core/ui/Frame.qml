import QtQuick
import ".."

// Panel backing in the material of the world that is showing (Theme.shape): armour, washed ink, parchment, lacquer
// plates, web, a poster, or plain ink. The edges reach `pad` px outside, so leave room around the panel.
// accent = Theme.you (the owner's panels) or Theme.agent (the System: its own ground and the ◆ mark).
Item {
    id: f

    property color accent: Theme.you
    property real tint: 0.86          // plain ink only: how much ink covers the blurred scenery
    property bool mark: height > 90   // the ◆ of agents' panels
    readonly property int pad: 26
    readonly property bool system: Qt.colorEqual(accent, Theme.agent)

    Image { id: scenery; source: Theme.shape === "ink" ? Theme.glass : ""; asynchronous: true; visible: false }
    ShaderEffect {
        x: -f.pad; y: -f.pad
        width: f.width + 2 * f.pad
        height: f.height + 2 * f.pad
        layer.enabled: true            // drawn once, kept as a picture
        property real pad: f.pad
        property real kind: Math.max(0, ["suit", "wash", "parchment", "plates", "web", "poster", "ink"].indexOf(Theme.shape))
        property real system: f.system ? 1 : 0
        property size size: Qt.size(width, height)
        property real tint: f.tint
        property real glassOn: scenery.status === Image.Ready ? 1 : 0
        property vector4d radii: Qt.vector4d(Theme.corners[0], Theme.corners[1], Theme.corners[2], Theme.corners[3])
        property color ca: f.system ? Theme.abyss : Theme.panel
        property color cb: f.system ? Qt.darker(Theme.abyss, 1.12) : Theme.ink
        property color edge: f.accent
        property color line: Theme.line
        property color shade: Theme.shade
        property variant glass: scenery
        fragmentShader: "shaders/panel.frag.qsb"
    }
    Rectangle {
        visible: f.system && f.mark
        anchors { right: parent.right; top: parent.top; margins: 13 }
        width: 8; height: 8; rotation: 45
        color: Theme.agent
    }
}
