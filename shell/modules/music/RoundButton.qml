import QtQuick
import QtQuick.Shapes
import qs.core

// A control on the stage: a drawn sign (SVG path in a 24 box) and, for the main one, the world's hot shape behind it.
Item {
    id: b

    property string sign: ""
    property string label: ""
    property bool main: false
    property color fill: Theme.hot
    property color ink: Theme.hotFg
    property real size: 52
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.35
    scale: tap.pressed ? 0.92 : hover.hovered ? 1.06 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motion.fade } }
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()

    Rectangle {
        anchors.fill: parent
        visible: b.main
        readonly property real k: b.size / 2 / 30
        topLeftRadius: Math.min(b.size / 2, Theme.corners[0] * k); topRightRadius: Math.min(b.size / 2, Theme.corners[1] * k)
        bottomRightRadius: Math.min(b.size / 2, Theme.corners[2] * k); bottomLeftRadius: Math.min(b.size / 2, Theme.corners[3] * k)
        color: b.fill
    }
    Shape {
        width: 24; height: 24
        anchors.centerIn: parent
        scale: b.size * (b.main ? 0.46 : 0.56) / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: b.main ? b.ink : Theme.over; strokeWidth: -1; PathSvg { path: b.sign } }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: b.clicked() }
}
