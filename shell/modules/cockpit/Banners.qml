pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// Game of Thrones: house banners unroll from the top. One Piece: wanted posters are slapped on. A candle is the battery.
Item {
    id: root

    property var info
    property bool on: false
    readonly property bool poster: Theme.shape === "poster"
    readonly property color letters: Theme.paper.hslLightness < 0.5 ? Theme.paper : Theme.ink   // the poster stays pale by night

    Reveal {
        on: root.on
        wait: 60
        x: root.width * 0.055
        y: root.height * 0.10
        width: 460
        height: 240
        CockpitText { id: time; text: root.info.time; height: root.poster ? 130 : 151; verticalAlignment: Text.AlignVCenter; weight: root.poster ? Font.Normal : Font.Medium; font { family: Theme.fontTitle; pixelSize: root.poster ? 128 : 151 } }
        CockpitText { anchors { top: time.bottom; topMargin: 14 } text: root.info.day; font { pixelSize: 21 } }
    }
    Reveal {
        on: root.on
        wait: 200
        x: root.width * 0.055
        y: root.height * 0.81 - height
        width: 520
        height: 290
        ShaderEffect {   // 290 px for the mockup's 300 units, and room for the glow
            x: -60 * 290 / 300
            y: -120 * 290 / 300
            width: 210 * 290 / 300
            height: 460 * 290 / 300
            property real value: root.info.battery.f
            fragmentShader: "shaders/candle.frag.qsb"
        }
        Column {
            anchors { left: parent.left; leftMargin: 111; bottom: parent.bottom }
            CockpitText { text: root.info.battery.title; weight: Font.DemiBold; font { pixelSize: 25 } }
            Repeater {
                model: [root.info.battery.rest, root.info.memory.short, root.info.disk.short]
                CockpitText { required property string modelData; text: modelData; height: 27.5; verticalAlignment: Text.AlignVCenter; font { pixelSize: 19 } }
            }
        }
    }
    Row {
        id: list
        readonly property real cell: (Math.min(root.width * 0.51, 680) - 3 * spacing) / 4
        anchors { right: parent.right; rightMargin: root.width * 0.045 }
        y: root.poster ? root.height * 0.05 : 0
        spacing: root.poster ? 14 : 16
        Repeater {
            model: root.info.cards
            Reveal {
                id: card
                required property var modelData
                required property int index
                readonly property bool hot: modelData.state === "needs"
                on: root.on
                wait: 80 + index * 90
                time: root.poster ? Theme.motion.slash : Theme.motion.stamp
                curve: root.poster ? [0.3, 0, 0.2, 1.25, 1, 1] : Theme.ease.out
                width: list.cell
                height: root.poster ? words.y + words.height + 16 : root.height * [0.485, 0.39, 0.39, 0.338][index % 4]
                rotation: root.poster ? [-2.5, 1.6, -1.2, 2.4][index % 4] * t + 9 * (1 - t) : 0
                scale: root.poster ? 1.5 - 0.5 * t : 1
                Loader { anchors.fill: parent; sourceComponent: root.poster ? paper : cloth }
                Component {
                    id: cloth
                    ShaderEffect {
                        property size size: Qt.size(width, height)
                        property real t: card.t
                        property real dye: card.index % 4
                        property real hot: card.hot ? 1 : 0
                        fragmentShader: "shaders/cloth.frag.qsb"
                    }
                }
                Component {
                    id: paper
                    Item {
                        ShaderEffect {
                            anchors { fill: parent; margins: -pad }
                            property real pad: 34
                            property size size: Qt.size(width, height)
                            property real hot: card.hot ? 1 : 0
                            fragmentShader: "shaders/poster.frag.qsb"
                        }
                        CockpitText { anchors.horizontalCenter: parent.horizontalCenter; y: 8; text: "WANTED"; font { family: Theme.fontTitle; pixelSize: 24 } color: root.letters }
                        Rectangle { x: 10; y: 46; width: parent.width - 20; height: 92; color: Theme.wood; antialiasing: true }
                    }
                }
                Sigil { anchors.horizontalCenter: parent.horizontalCenter; y: root.poster ? 61 : card.height * 0.38; index: card.index; color: root.poster ? Theme.over : Theme.palette.winAccent }
                Column {
                    id: words
                    x: 10
                    y: root.poster ? 148 : card.height * 0.38 + 78
                    width: parent.width - 20
                    spacing: root.poster ? 2 : 6
                    CockpitText { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: card.modelData.name; weight: root.poster ? Font.Normal : Font.DemiBold; font { family: Theme.fontTitle; pixelSize: root.poster ? 19 : 18 } color: root.poster ? root.letters : Theme.over }
                    CockpitText { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: card.modelData.text; font { pixelSize: 17 } color: root.poster ? root.letters : Theme.over }
                }
                Press { label: card.modelData.name + ", " + card.modelData.text; onPicked: root.info.pick(card.modelData); onContainsMouseChanged: card.z = containsMouse ? 1 : 0 }
            }
        }
    }
    Reveal {
        on: root.on
        wait: 480
        x: root.width * 0.955 - width
        y: root.height * 0.81 - height
        width: Math.min(root.width * 0.40, 500)
        height: say.height
        Say { id: say; room: parent.width; anchors.right: parent.right; horizontalAlignment: Text.AlignRight; weight: Font.Medium; font { pixelSize: 27 } text: root.info.say + (root.info.more > 0 ? "\n" + root.info.more + " more in Orca." : "") }
    }
}
