import QtQuick
import ".."

// Words in the world's reading face (or its title face with `title`), on a panel. Use this instead of Text: Qt opens a
// variable font at its thinnest and ignores font.weight, so the weight is also set on the font's own axis.
// Always plain: Qt would read a message with "<img src=...>" in it as a web page and fetch the picture.
Text {
    property bool title: false
    property int weight: title ? 600 : 500
    textFormat: Text.PlainText
    font.family: title ? Theme.fontTitle : Theme.fontRead
    font.pixelSize: title ? 18 : 16
    font.weight: weight
    font.variableAxes: ({ "wght": weight })
    color: Theme.paper
}
