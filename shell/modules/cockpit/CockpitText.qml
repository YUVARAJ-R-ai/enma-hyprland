import QtQuick
import qs.core

// Text on the cockpit. The worlds' fonts are variable and loaded from a file, where Qt ignores font.weight: use `weight`, which sets the axis too.
Text {
    property int weight: Font.Normal
    textFormat: Text.PlainText   // shows titles from other programs
    font.family: Theme.fontRead
    font.weight: weight
    font.variableAxes: ({ "wght": weight })
    color: Theme.over
}
