pragma ComponentBehavior: Bound
import QtQuick
import ".."

// One-of-N picker for variants and enum options.
Row {
    id: seg
    property var choices: []
    property string current: ""
    signal picked(string value)
    spacing: 4

    Repeater {
        model: seg.choices
        Chip {
            required property string modelData
            implicitHeight: 32
            text: modelData
            active: modelData === seg.current
            onClicked: seg.picked(modelData)
        }
    }
}
