import QtQuick
import qs.core

// The place a dragged window will take, lit in the world's colours. It jumps between places and only fades.
Item {
    id: root

    property var place: null      // rect in this item's own px, or null
    readonly property bool active: glow.opacity > 0
    property var last: ({ x: 0, y: 0, w: 0, h: 0 })
    onPlaceChanged: {
        if (place) {
            last = place
            if (glow.opacity === 0 || !leave.running) pop.restart()
            leave.stop()
        } else if (glow.opacity > 0) { pop.stop(); leave.restart() }
    }

    Item {
        id: glow
        x: root.last.x; y: root.last.y
        width: root.last.w; height: root.last.h
        opacity: 0
        Rectangle { anchors.fill: parent; radius: Theme.radius; color: Theme.accent; opacity: 0.16 }
        Rectangle { anchors.fill: parent; radius: Theme.radius; color: "transparent"; border.width: 3; border.color: Theme.palette.winAccent }
        Flourish { anchors.fill: parent; t: 0.7 }
    }
    ParallelAnimation {
        id: pop
        NumberAnimation { target: glow; property: "opacity"; from: 0.35; to: 1; duration: Theme.motion.fade }
        NumberAnimation { target: glow; property: "scale"; from: 0.97; to: 1; duration: Theme.motion.fade; easing.type: Easing.OutCubic }
    }
    NumberAnimation { id: leave; target: glow; property: "opacity"; to: 0; duration: Theme.motion.fade }
}
