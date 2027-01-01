import QtQuick
import Quickshell.Wayland
import qs.core
import "roll.js" as R

// The snapshot trick (spec 6.3): one captured frame of the window rolls in 3D from its old slot
// to the new one, then dissolves into the real window. Under 600 ms; movement, scale, rotation
// and opacity only.
Item {
    id: root

    readonly property string moduleId: "roll"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property string style: opts.style || "swing"
    readonly property alias capture: shot
    readonly property bool active: anim.running
    property var kf: R.keyframes("swing")

    function play(from, to) {
        kf = R.keyframes(style)
        if (!kf || !from || !to) return false
        frame.width = from.w
        frame.height = from.h
        frame.opacity = 1
        px.from = from.x; px.to = to.x
        py.from = from.y; py.to = to.y
        sx.to = to.w / Math.max(1, from.w)
        sy.to = to.h / Math.max(1, from.h)
        a1.from = kf.angles[0]; a1.to = kf.angles[1]
        a2.from = kf.angles[1]; a2.to = kf.angles[2]
        anim.restart()
        return true
    }

    Item {
        id: frame
        visible: root.active
        ScreencopyView { id: shot; anchors.fill: parent; live: false }
        Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.you; border.width: 1; opacity: 0.6 }
        transform: [
            Scale { id: size; origin.x: 0; origin.y: 0 },
            Rotation { id: rot; origin.x: frame.width / 2; origin.y: frame.height / 2; axis.x: root.kf ? root.kf.axis.x : 0; axis.y: root.kf ? root.kf.axis.y : 1; axis.z: root.kf ? root.kf.axis.z : 0 }
        ]
    }

    SequentialAnimation {
        id: anim
        ParallelAnimation {
            NumberAnimation { id: px; target: frame; property: "x"; duration: Theme.motion.roll * 0.8; easing.type: Easing.InOutCubic }
            NumberAnimation { id: py; target: frame; property: "y"; duration: Theme.motion.roll * 0.8; easing.type: Easing.InOutCubic }
            NumberAnimation { id: sx; target: size; property: "xScale"; from: 1; duration: Theme.motion.roll * 0.8 }
            NumberAnimation { id: sy; target: size; property: "yScale"; from: 1; duration: Theme.motion.roll * 0.8 }
            SequentialAnimation {
                NumberAnimation { id: a1; target: rot; property: "angle"; duration: Theme.motion.roll * 0.4; easing.type: Easing.OutQuad }
                NumberAnimation { id: a2; target: rot; property: "angle"; duration: Theme.motion.roll * 0.4; easing.type: Easing.InQuad }
            }
        }
        NumberAnimation { target: frame; property: "opacity"; to: 0; duration: Theme.motion.roll * 0.2 }
    }
}
