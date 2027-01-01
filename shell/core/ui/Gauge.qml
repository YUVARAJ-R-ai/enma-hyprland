import QtQuick
import QtQuick.Shapes
import ".."

// Ring gauge, drawn once per value change. Amber from `warn`, red (the owner must act) from `crit`.
Item {
    id: g

    property real value: 0          // 0..1
    property real warn: 0.85
    property real crit: 0.95
    property string label: ""
    property string caption: ""
    property int thickness: 7
    readonly property color level: g.levelColor(value)

    function levelColor(v) { return v >= crit ? Theme.you : v >= warn ? Theme.amber : Theme.paper }

    implicitWidth: 72
    implicitHeight: 72

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(Theme.paper, 0.16)
            strokeWidth: g.thickness
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: g.width / 2; centerY: g.height / 2; radiusX: g.width / 2 - g.thickness; radiusY: radiusX; startAngle: 135; sweepAngle: 270 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: g.level
            strokeWidth: g.thickness
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: g.width / 2; centerY: g.height / 2; radiusX: g.width / 2 - g.thickness; radiusY: radiusX; startAngle: 135; sweepAngle: 270 * Math.max(0, Math.min(1, g.value)) }
        }
    }
    Label {
        anchors.centerIn: parent
        text: g.label
        font.family: Theme.fontData
        font.pixelSize: Math.max(13, g.height / 4.2)
        color: g.level
    }
    Label {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 2 }
        width: g.width + 40
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: g.caption
        font.pixelSize: 15
        color: Theme.muted
    }
}
