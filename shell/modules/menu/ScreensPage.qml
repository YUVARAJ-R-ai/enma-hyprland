pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.screens
import "../../services/screens/screens.js" as S

Column {
    id: page
    spacing: 8
    Component.onCompleted: Screens.look()

    ScreenChoices { visible: Screens.projector !== null; width: parent.width; modes: S.MODES; current: Screens.mode; onPicked: id => Screens.choose(id) }
    SettingRow { visible: Screens.projector === null; title: "No second screen"; sub: "Plug in a projector or TV and a small menu opens by itself. Super+Alt+P opens it at any time." }
    Repeater {
        model: Screens.list
        Column {
            id: one
            required property var modelData
            readonly property bool own: !!Screens.laptop && Screens.laptop.name === modelData.name
            readonly property string size: modelData.width + "x" + modelData.height
            readonly property var sizes: S.sizes(modelData, 5)
            width: page.width
            spacing: 6
            topPadding: 14
            MenuText { x: 4; text: S.title(one.modelData); font.pixelSize: 20; weight: 650 }
            MenuText { x: 4; visible: one.modelData.disabled; text: "Off now"; font.pixelSize: 14; color: Theme.muted }
            SettingRow {
                visible: !one.modelData.disabled && one.sizes.length > 1
                title: "Resolution"
                Segmented { choices: one.sizes.map(s => s.split("@")[0]); current: one.size; onPicked: v => { if (v !== current) Screens.set(one.modelData, { size: one.sizes.find(s => s.split("@")[0] === v) }) } }
            }
            SettingRow {
                visible: !one.modelData.disabled && (one.own || Screens.mode !== "duplicate")
                title: "Size of everything"
                Segmented { choices: ["100%", "125%", "150%", "200%"]; current: Math.round(one.modelData.scale * 100) + "%"; onPicked: v => { if (v !== current) Screens.set(one.modelData, { scale: parseInt(v) / 100 }) } }
            }
            SettingRow {
                visible: !one.own && Screens.mode === "extend"
                title: "It stands"
                sub: "Move the mouse off that edge of the laptop to reach it"
                Segmented { choices: S.SIDES; current: Screens.pref(one.modelData).side || "right"; onPicked: v => { if (v !== current) Screens.set(one.modelData, { side: v }) } }
            }
        }
    }
}
