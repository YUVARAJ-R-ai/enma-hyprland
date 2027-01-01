import QtQuick
import QtQuick.Shapes

// One of four house marks (62 x 62).
Shape {
    id: sig

    property int index: 0
    property color color
    readonly property var marks: ["M31 6 52 18v15c0 13-9 20-21 24C19 53 10 46 10 33V18z M22 31l7 8 13-16", "M8 50 26 18l10 16 6-9 13 25z", "M12 10h38v42H12z M20 22h22 M20 32h22 M20 42h12", "M31 5v52 M31 20 6 34v6l25-7 25 7v-6z M22 54h18"]
    width: 62
    height: 62
    preferredRendererType: Shape.CurveRenderer
    ShapePath { fillColor: "transparent"; strokeColor: sig.color; strokeWidth: 2.6; joinStyle: ShapePath.RoundJoin; PathSvg { path: sig.marks[sig.index % 4] } }
}
