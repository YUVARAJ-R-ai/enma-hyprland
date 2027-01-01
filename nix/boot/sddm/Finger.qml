import QtQuick
import QtQuick.Shapes

// The fingerprint at the end of the password line; a click starts the sensor, like Enter with nothing typed.
Shape {
    id: root
    property color ink: "#e9e1cf"
    signal pressed()
    preferredRendererType: Shape.CurveRenderer
    Accessible.role: Accessible.Button
    Accessible.name: "Use the fingerprint sensor"

    component Ridge: ShapePath { strokeColor: root.ink; strokeWidth: root.width / 15; fillColor: "transparent"; capStyle: ShapePath.RoundCap; scale: Qt.size(root.width / 24, root.width / 24) }
    Ridge { PathSvg { path: "M12 11v3c0 2.5-.5 4.6-1.4 6.5" } }
    Ridge { PathSvg { path: "M8.3 18.6c.8-1.6 1.2-3.2 1.2-5V11a2.5 2.5 0 0 1 5 0v2.6c0 2.2-.3 4.3-1 6.4" } }
    Ridge { PathSvg { path: "M5.4 16.4c.7-1.5 1.1-3 1.1-4.8V11a5.5 5.5 0 0 1 11 0v2.3c0 1.7-.15 3.3-.5 5" } }
    Ridge { PathSvg { path: "M3.7 12.6c.15-.5.2-1 .2-1.6a8.1 8.1 0 0 1 14.4-5.1M20 10c.1.3.1.6.1 1v2.2c0 .9 0 1.7-.1 2.5" } }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pressed() }
}
