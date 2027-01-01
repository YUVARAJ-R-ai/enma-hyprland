pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// The owner's main apps along the bottom.
Reveal {
    id: row

    property var info
    readonly property bool strokes: Theme.cockpit === "strokes"
    readonly property bool cloth: Theme.cockpit === "banners" && Theme.shape !== "poster"
    wait: 300
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
    width: line.width
    height: 44

    Row {
        id: line
        spacing: 10
        Repeater {
            model: row.info.apps
            Item {
                id: app
                required property var modelData
                width: name.implicitWidth + (row.strokes ? 28 : 40)
                height: row.height
                Rectangle {
                    anchors.fill: parent
                    topLeftRadius: row.strokes ? 0 : Math.min(20, Theme.corners[0]); topRightRadius: row.strokes ? 0 : Math.min(20, Theme.corners[1])
                    bottomRightRadius: row.strokes ? 0 : Math.min(20, Theme.corners[2]); bottomLeftRadius: row.strokes ? 0 : Math.min(20, Theme.corners[3])
                    color: row.strokes ? Theme.over : Theme.cockpit === "dial" ? Qt.tint(Theme.ground, Qt.alpha(Theme.drawing, press.lit ? 0.38 : 0.18)) : press.lit ? Theme.accent : Qt.tint(Theme.ground, Qt.alpha(Theme.drawing, 0.12))
                    opacity: row.strokes ? (press.lit ? 1 : 0) : 0.92
                }
                Rectangle { visible: row.strokes; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: Theme.over; opacity: 0.55 }
                CockpitText {
                    id: name
                    anchors.centerIn: parent
                    text: app.modelData.label
                    weight: Font.DemiBold; font { family: row.cloth ? Theme.fontTitle : Theme.fontRead; pixelSize: row.cloth ? 16 : Theme.shape === "poster" ? 18 : 17; capitalization: Font.MixedCase }
                    color: row.strokes && press.lit ? Theme.ground : Theme.over
                }
                Press { id: press; label: "Open " + app.modelData.label; onPicked: row.info.launch(app.modelData) }
            }
        }
    }
}
