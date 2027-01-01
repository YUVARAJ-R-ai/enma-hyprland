pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// Sekiro and Ink: the old Japanese hour written downwards, gauges as brush strokes, a red seal on whoever waits.
Item {
    id: root

    property var info
    property bool on: false
    readonly property real edge: width * 0.055
    readonly property real big: Math.min(height * 0.176, width * 0.11)

    Reveal {
        on: root.on
        x: root.edge
        y: root.height * 0.07
        width: root.big
        height: hour.height
        Column {
            id: hour
            Repeater {
                model: [root.info.hour.kanji, "の", "刻"]
                CockpitText { required property string modelData; text: modelData; width: root.big; height: root.big * 1.02; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font { pixelSize: root.big } }
            }
        }
    }
    Reveal {
        id: clock
        on: root.on
        wait: 90
        x: root.edge + root.big * 1.18
        y: root.height * 0.075
        width: root.width * 0.3
        height: 200
        CockpitText { id: time; text: root.info.time; font { pixelSize: root.big * 0.57 } lineHeight: 0.8 }
        CockpitText { anchors { top: time.bottom; topMargin: 2 } text: root.info.day + "\nHour of the " + root.info.hour.animal; font { pixelSize: 18 } lineHeight: 1.1 }
    }
    Column {
        x: clock.x
        y: root.height * 0.39
        width: root.width * 0.35
        spacing: 12
        Repeater {
            model: [root.info.battery, root.info.memory, root.info.disk]
            Reveal {
                id: bar
                required property var modelData
                required property int index
                on: root.on
                wait: 160 + index * 110
                width: parent.width
                height: 60
                CockpitText { text: bar.modelData.short; font { pixelSize: 17 } }
                ShaderEffect {
                    y: 26
                    width: parent.width
                    height: 34
                    property real value: bar.modelData.f
                    property real t: bar.t
                    property real seed: bar.index + 1
                    property color ink: bar.index ? Theme.over : Theme.hot
                    fragmentShader: "shaders/stroke.frag.qsb"
                }
            }
        }
    }
    Column {
        id: list
        x: root.width * 0.945 - width
        y: root.height * 0.11
        width: Math.min(root.width * 0.29, 380)
        spacing: 17
        Repeater {
            model: root.info.cards
            Reveal {
                id: card
                required property var modelData
                required property int index
                readonly property bool hot: modelData.state === "needs"
                on: root.on
                wait: 120 + index * 70
                width: list.width
                height: words.height + 17
                Column {
                    id: words
                    width: parent.width - (card.hot ? 66 : 0)
                    CockpitText { width: parent.width; elide: Text.ElideRight; text: card.modelData.name; font { pixelSize: 25; underline: press.containsMouse } lineHeight: 0.95 }
                    CockpitText { width: parent.width; elide: Text.ElideRight; text: card.modelData.text; font { pixelSize: 17 } }
                }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1.5; color: Theme.over; opacity: 0.35 }
                Reveal {   // hanko: pressed on last, a little crooked
                    id: seal
                    on: root.on && card.hot
                    wait: 500 + card.index * 90
                    time: Theme.motion.slash
                    curve: [0.5, 0, 0.2, 1.4, 1, 1]
                    visible: card.hot
                    anchors.right: parent.right
                    width: 52
                    height: 52
                    rotation: -14 + 10 * t
                    scale: 1.7 - 0.7 * t
                    Rectangle { anchors.fill: parent; antialiasing: true; topLeftRadius: 3; topRightRadius: 13; bottomRightRadius: 13; bottomLeftRadius: 13; color: Theme.hot }
                    CockpitText { anchors.centerIn: parent; text: "待"; font { pixelSize: 32 } color: Theme.hotFg }
                }
                Press { id: press; label: card.modelData.name + ", " + card.modelData.text; onPicked: root.info.pick(card.modelData) }
            }
        }
        CockpitText { visible: root.info.more > 0; text: root.info.more + " more in Orca"; font { pixelSize: 17 } }
    }
    Reveal {
        on: root.on
        wait: 420
        x: list.x
        y: root.height * 0.81 - height
        width: list.width
        height: say.height
        Say { id: say; room: parent.width; text: root.info.say }
    }
}
