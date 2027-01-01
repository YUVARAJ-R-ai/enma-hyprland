import QtQuick
import qs.core

// One piece of the cockpit arriving after `wait` ms: it fades in while `t` goes 0 -> 1 for its own movement.
Item {
    id: r

    property bool on: false
    property int wait: 0
    property int time: Theme.motion.stamp
    property var curve: Theme.ease.out
    property real t: 0
    opacity: 0

    onOnChanged: { arrive.stop(); if (on) { opacity = 0; t = 0; arrive.start() } }

    SequentialAnimation {
        id: arrive
        PauseAnimation { duration: r.wait }
        ParallelAnimation {
            NumberAnimation { target: r; property: "opacity"; to: 1; duration: Theme.motion.spark }
            NumberAnimation { target: r; property: "t"; to: 1; duration: r.time; easing.type: Easing.BezierSpline; easing.bezierCurve: r.curve }
        }
    }
}
