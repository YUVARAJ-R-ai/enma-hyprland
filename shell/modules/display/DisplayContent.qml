pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.audio
import qs.services.screens
import "../../services/screens/screens.js" as S

FocusScope {
    id: root
    signal done()
    property int at: 0
    readonly property var modes: S.MODES
    readonly property bool trying: Screens.trial !== null
    implicitHeight: col.implicitHeight + 48

    function begin() {   // Enter repeats what was chosen last time on this screen
        const last = Screens.pref(Screens.projector).mode || (Screens.mode === "extend" ? "duplicate" : Screens.mode)
        at = Math.max(0, modes.findIndex(m => m.id === last))
        forceActiveFocus()
    }
    function pick(id) { Screens.choose(id); if (id !== "projector") done() }
    focus: true
    Keys.onPressed: e => {
        const n = e.key - Qt.Key_1
        if (trying) {
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { Screens.keep(); done() }
            else if (e.key === Qt.Key_Escape) { Screens.undo(); done() } else return
        } else if (!Screens.projector) return
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) at = (at + 1) % modes.length
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) at = (at + modes.length - 1) % modes.length
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) pick(modes[at].id)
        else if (n >= 0 && n < modes.length) pick(modes[n].id)
        else return
        e.accepted = true
    }

    Frame { anchors.fill: parent; accent: Theme.you }
    Column {
        id: col
        x: 24; y: 24
        width: parent.width - 48
        spacing: 16
        Item {
            width: parent.width; height: 52
            Column {
                Label { title: true; text: root.trying ? "Can you see this?" : Screens.projector ? S.title(Screens.projector) : "No second screen"; font.pixelSize: 24; weight: 600; color: Theme.paper }
                Label { text: root.trying ? "Enter keeps it. If you do nothing, it goes back in 15 seconds." : Screens.projector ? "What should it show?" : "Plug in the cable and this opens by itself."; color: Theme.muted }
            }
            Chip { visible: !root.trying; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Screen settings"; onClicked: { root.done(); Bus.send("menu", "open", "screens") } }
        }
        Row {
            visible: root.trying
            spacing: 10
            Chip { implicitHeight: 48; active: true; text: "Keep it"; onClicked: { Screens.keep(); root.done() } }
            Chip { implicitHeight: 48; text: "Go back"; onClicked: { Screens.undo(); root.done() } }
        }
        ScreenChoices { visible: !root.trying && Screens.projector !== null; width: parent.width; modes: root.modes; current: Screens.mode; at: root.at; onPicked: id => root.pick(id) }
        Flow {   // the usual next problem: the sound comes out of the wrong place
            visible: !root.trying && Screens.projector !== null && Audio.outputs.length > 1
            width: parent.width; spacing: 8
            Label { height: 34; verticalAlignment: Text.AlignVCenter; text: "Sound from"; color: Theme.muted }
            Repeater {
                model: Audio.outputs
                Chip { required property var modelData; text: Audio.label(modelData); active: Audio.output === modelData; onClicked: Audio.use(modelData) }
            }
        }
    }
}
