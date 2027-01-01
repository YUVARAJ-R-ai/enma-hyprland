pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// One flourish around a window-sized item. Four thin strips cover the frame and its rounded corners.
Item {
    id: root

    property string shape: Theme.shape
    property real radius: Theme.radius
    readonly property int out: 14                        // px outside the window: the gap, never a neighbour's content
    readonly property real deep: Math.ceil(radius) + 2   // px inside, for the corner arcs only
    readonly property var looks: ({
        suit: [0, Theme.hot, Theme.accent],
        wash: [1, Theme.hot, Theme.shade],
        parchment: [2, Theme.frost, Theme.frost],
        plates: [3, Theme.accent, Theme.accent],
        web: [4, Theme.over, Theme.you],
        poster: [5, Theme.panel, Theme.wood],
        ink: [6, Theme.drawing, Theme.hot]
    })
    readonly property var look: looks[shape] || looks.ink
    property real t: 0

    property bool late: false        // the window itself glides in slowly: let it come closer first
    signal finished()

    function play() { t = 0; run.restart() }

    SequentialAnimation {
        id: run
        onFinished: root.finished()
        PauseAnimation { duration: root.late ? Theme.motion.fade : 0 }
        NumberAnimation { target: root; property: "t"; from: 0; to: 1; duration: Theme.motion.whisper }
    }

    Repeater {
        model: [
            Qt.vector4d(-root.out, -root.out, root.width + 2 * root.out, root.out + root.deep),
            Qt.vector4d(-root.out, root.height - root.deep, root.width + 2 * root.out, root.out + root.deep),
            Qt.vector4d(-root.out, root.deep, root.out + 3, root.height - 2 * root.deep),
            Qt.vector4d(root.width - 3, root.deep, root.out + 3, root.height - 2 * root.deep)
        ]
        ShaderEffect {
            required property vector4d modelData
            readonly property vector4d strip: modelData
            readonly property real t: root.t
            readonly property real radius: root.radius
            readonly property real kind: root.look[0]
            readonly property size size: Qt.size(root.width, root.height)
            readonly property color a: root.look[1]
            readonly property color b: root.look[2]
            x: modelData.x; y: modelData.y
            width: modelData.z; height: modelData.w
            fragmentShader: Qt.resolvedUrl("shaders/flourish.frag.qsb")
        }
    }
}
