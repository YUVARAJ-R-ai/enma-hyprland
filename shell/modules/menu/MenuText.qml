import QtQuick
import qs.core

// Text in the world's reading font. These are variable fonts, Ink's installed one too: they ignore font.weight, so the
// thickness is set on the axis (and only there: both together smear). Sekiro's font has a single weight and keeps it.
Text {
    property int weight: 500
    font.family: Theme.fontRead
    font.pixelSize: 17
    font.variableAxes: ({ wght: weight })
    color: Theme.paper
    elide: Text.ElideRight
    textFormat: Text.PlainText
}
