import QtQuick
import qs.core

// Text in the world's reading font. The worlds' fonts are variable files whose weight only follows the axis,
// so `heavy` sets both the axis and the ordinary weight.
Text {
    property int heavy: 500
    textFormat: Text.PlainText
    renderType: Text.NativeRendering   // the shared glyph cache mixes up two weights of one variable font
    font.family: Theme.fontRead
    font.weight: heavy
    font.variableAxes: ({ wght: heavy })
    color: Theme.paper
}
