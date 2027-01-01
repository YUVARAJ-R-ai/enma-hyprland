import QtQuick
import QtQuick.Shapes

// A 24x24 line drawing (an SVG path) at any size.
Item {
    id: ic
    property string path: ""
    property color color
    property real size: 28
    width: size; height: size

    Shape {
        width: 24; height: 24
        scale: ic.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: ic.color
            strokeWidth: 1.7
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: ic.path }
        }
    }
}
