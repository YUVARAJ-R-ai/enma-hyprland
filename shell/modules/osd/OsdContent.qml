import QtQuick
import QtQuick.Shapes
import qs.core

// Brush Stroke (spec 5.7): the level is an ink stroke painted left to right. The stroke is drawn
// once; only its xScale moves (R6). Shown on change, then fades.
Item {
    id: root

    property string kind: "volume"      // volume | brightness
    property real value: 0
    property bool muted: false
    property bool showing: false
    readonly property bool active: showing || fade.running
    readonly property real painted: reveal.xScale

    implicitWidth: 380
    implicitHeight: 76
    opacity: 0

    function show(k, v, isMuted) {
        kind = k
        value = Math.max(0, Math.min(1, v))
        muted = !!isMuted
        fade.stop()
        opacity = 1
        showing = true
        paint.restart()
        hold.restart()
    }

    Frame { anchors.fill: parent }
    Text {
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        text: root.kind === "brightness" ? "光" : (root.muted ? "黙" : "音")
        font.family: Theme.fontKanji
        font.pixelSize: 26
        color: root.muted ? Theme.muted : Theme.paper
    }
    Item {
        id: stroke
        x: 56
        width: parent.width - 110
        height: 22
        anchors.verticalCenter: parent.verticalCenter
        Shape {   // faint full-length guide
            anchors.fill: parent
            opacity: 0.18
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Theme.paper; strokeColor: "transparent"
                startX: 0; startY: stroke.height * 0.55
                PathCubic { x: stroke.width; y: stroke.height * 0.4; control1X: stroke.width * 0.3; control1Y: 0; control2X: stroke.width * 0.7; control2Y: stroke.height * 0.2 }
                PathCubic { x: 0; y: stroke.height * 0.55; control1X: stroke.width * 0.7; control1Y: stroke.height; control2X: stroke.width * 0.3; control2Y: stroke.height * 0.9 }
            }
        }
        Item {
            width: stroke.width
            height: stroke.height
            transform: Scale { id: reveal; origin.x: 0; xScale: 0 }
            Shape {   // the brush: thick in the middle, dry at the tail
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: root.muted ? Theme.muted : Theme.you; strokeColor: "transparent"
                    startX: 0; startY: stroke.height * 0.5
                    PathCubic { x: stroke.width; y: stroke.height * 0.45; control1X: stroke.width * 0.25; control1Y: -2; control2X: stroke.width * 0.75; control2Y: stroke.height * 0.25 }
                    PathCubic { x: 0; y: stroke.height * 0.5; control1X: stroke.width * 0.75; control1Y: stroke.height * 0.75; control2X: stroke.width * 0.25; control2Y: stroke.height + 2 }
                }
            }
        }
    }
    Text {
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        text: Math.round(root.value * 100)
        font.family: Theme.fontData
        font.pixelSize: 14
        color: Theme.paper
    }

    NumberAnimation { id: paint; target: reveal; property: "xScale"; to: root.value; duration: Theme.motion.brush; easing.type: Easing.OutCubic }
    Timer { id: hold; interval: 1200; onTriggered: { root.showing = false; fade.restart() } }
    NumberAnimation { id: fade; target: root; property: "opacity"; to: 0; duration: Theme.motion.fade }
}
