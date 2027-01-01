pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.audio

Column {
    id: page
    property bool showing: true          // the settings are on screen: only then is the microphone listened to
    spacing: 6
    Binding { target: Audio; property: "watching"; value: page.showing }
    Component.onDestruction: Audio.watching = false

    component Head: MenuText { x: 4; height: 40; verticalAlignment: Text.AlignVCenter; font.pixelSize: 20; weight: 650 }
    component Device: SettingRow {
        id: d
        required property var modelData
        property bool app: false
        readonly property var audio: modelData.audio
        readonly property bool used: !app && (Audio.output === modelData || Audio.input === modelData)
        title: app ? Audio.appName(modelData) : Audio.label(modelData)
        sub: used ? "In use" : app ? "" : "Click to use this one"
        subColor: used ? Theme.you : Theme.muted
        pressable: !app && !used
        chosen: used
        onClicked: Audio.use(modelData)
        Slider { anchors.verticalCenter: parent.verticalCenter; width: 230; value: d.audio ? d.audio.volume : 0; opacity: d.audio && d.audio.muted ? .4 : 1; onMoved: v => { if (d.audio) d.audio.volume = v } }
        MenuText { anchors.verticalCenter: parent.verticalCenter; width: 52; horizontalAlignment: Text.AlignRight; text: d.audio ? Math.round(d.audio.volume * 100) + "%" : "" }
        Chip { anchors.verticalCenter: parent.verticalCenter; width: 78; text: d.audio && d.audio.muted ? "Muted" : "Mute"; active: !!d.audio && d.audio.muted; onClicked: if (d.audio) d.audio.muted = !d.audio.muted }
    }
    component Asleep: SettingRow {
        required property var modelData
        title: modelData.label
        sub: modelData.card + ". It is switched off"
        Chip { text: "Turn on"; onClicked: Audio.wake(modelData) }
    }

    Head { text: "Speakers and headphones" }
    Repeater { model: Audio.outputs; Device {} }
    Repeater { model: Audio.asleep.filter(a => !a.input); Asleep {} }
    SettingRow {
        visible: !!Audio.jack && Audio.jack.ports.length > 1
        title: "The laptop's own sound goes to"
        sub: "For when the earphones are plugged in but the speaker keeps playing"
        Repeater {
            model: Audio.jack ? Audio.jack.ports : []
            Chip { required property var modelData; anchors.verticalCenter: parent.verticalCenter; text: modelData.label; active: modelData.index === Audio.jack.route; onClicked: Audio.route(modelData.index) }
        }
    }
    SettingRow {
        title: "Switch to earphones by itself"
        sub: "When you plug them in or connect them. Pull them out, and the sound goes back to where it was."
        Toggle { anchors.verticalCenter: parent.verticalCenter; checked: Audio.follow; onToggled: v => Settings.put("osd", "follow", v) }
    }
    MenuText { x: 20; visible: !Audio.outputs.length; text: "No speakers found"; color: Theme.muted }

    Head { text: "Microphone" }
    Repeater { model: Audio.inputs; Device {} }
    Repeater { model: Audio.asleep.filter(a => a.input); Asleep {} }
    MenuText { x: 20; visible: !Audio.inputs.length; text: "No microphone is on"; color: Theme.muted }
    SettingRow {
        visible: Audio.input !== null
        title: "Say something"
        sub: Audio.input && Audio.input.audio && Audio.input.audio.muted ? "The microphone is muted" : "The bar moves when it hears you. Nothing is recorded."
        Plate {
            anchors.verticalCenter: parent.verticalCenter
            width: 340; height: 12; clip: true
            Rectangle { width: parent.width; height: parent.height; radius: height / 2; color: Theme.hot; transformOrigin: Item.Left; scale: 1; x: -width * (1 - Audio.heard); Behavior on x { NumberAnimation { duration: Theme.motion.whisper } } }
        }
    }
    SettingRow { visible: Audio.recording.length > 0; title: "Listening now"; sub: Audio.recording.map(n => Audio.appName(n)).filter((n, i, a) => a.indexOf(n) === i).join(", "); subColor: Theme.amber }

    Head { visible: Audio.playing.length > 0; text: "Apps playing sound" }
    Repeater { model: Audio.playing; Device { app: true } }
}
