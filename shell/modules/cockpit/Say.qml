import QtQuick

// The one sentence about what needs the owner. Lines of similar length, never a lonely last word.
CockpitText {
    id: say

    property real room: 400
    readonly property int rows: Math.ceil(one.advanceWidth / room)
    width: rows > 1 ? Math.min(room, one.advanceWidth / rows * 1.3) : room
    wrapMode: Text.Wrap
    font.pixelSize: 25
    weight: Font.DemiBold
    TextMetrics { id: one; font: say.font; text: say.text }
}
