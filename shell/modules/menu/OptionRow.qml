pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import "model.js" as Model

// One option: a label and the control for its type (bool, enum, int, string, list).
SettingRow {
    id: row
    required property var modelData   // one row from model.rows(...).options
    readonly property var option: modelData
    signal edited(var value)

    title: option.label
    sub: option.rebuild ? "applies after a rebuild" : ""
    subColor: Theme.amber
    pressable: option.type === "bool"     // the whole row is the switch
    onClicked: edited(!option.value)

    Loader {
        sourceComponent: row.option.type === "bool" ? boolC
            : row.option.type === "enum" ? enumC
            : row.option.type === "int" ? intC
            : textC
    }

    Component {
        id: boolC
        Toggle { checked: row.option.value === true; onToggled: v => row.edited(v) }
    }
    Component {
        id: enumC
        Segmented { choices: row.option.choices; current: String(row.option.value); onPicked: v => row.edited(v) }
    }
    Component {
        id: intC
        Row {
            spacing: 12
            Chip { text: "−"; onClicked: row.edited(Model.stepped(row.option, -1)) }
            MenuText { anchors.verticalCenter: parent.verticalCenter; width: 76; horizontalAlignment: Text.AlignHCenter; text: row.option.value + row.option.unit }
            Chip { text: "+"; onClicked: row.edited(Model.stepped(row.option, 1)) }
        }
    }
    Component {
        id: textC
        Field {
            width: 300
            text: row.option.type === "list" ? Model.formatList(row.option.value) : String(row.option.value)
            // Commit on Enter or focus loss, not per keystroke: one save per edit.
            onDone: t => row.edited(row.option.type === "list" ? Model.parseList(t) : t)
        }
    }
}
