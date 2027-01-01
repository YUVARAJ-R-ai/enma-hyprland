pragma ComponentBehavior: Bound
import QtQuick
import ".."

// Deflect (spec 5.7): dismissing throws a spark, like a parried blade. Eight shards fly out once.
Item {
    id: sp

    property color color: Theme.you
    property real t: 0
    property real cx: 0
    property real cy: 0
    readonly property bool active: anim.running

    function play(px, py) { cx = px; cy = py; anim.restart(); Sounds.play("tink") }

    Repeater {
        model: 8
        Rectangle {
            required property int index
            readonly property real a: index * Math.PI / 4 + 0.3
            width: 7
            height: 2
            radius: 1
            color: sp.color
            rotation: a * 180 / Math.PI
            x: sp.cx + Math.cos(a) * sp.t * 30
            y: sp.cy + Math.sin(a) * sp.t * 30
            opacity: sp.active ? 1 - sp.t : 0
        }
    }

    NumberAnimation { id: anim; target: sp; property: "t"; from: 0; to: 1; duration: Theme.motion.spark; easing.type: Easing.OutCubic }
}
