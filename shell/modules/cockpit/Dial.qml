pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.core

// Iron Man, Loki, Spider-Man: one big dial (battery, memory, disk) that spins into place, and angled plates for agents.
Item {
    id: root

    property var info
    property bool on: false

    component Ring: Reveal {
        id: ring
        property real from: 0
        property real r: 200
        property real value: 0
        property real thick: 8
        property color ink: Theme.over
        width: 600; height: 600
        rotation: from * (1 - t)
        scale: 1.25 - 0.25 * t
        on: root.on
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(Theme.drawing, 0.2); strokeWidth: ring.thick; capStyle: ShapePath.FlatCap; PathAngleArc { centerX: 300; centerY: 300; radiusX: ring.r; radiusY: ring.r; startAngle: 135; sweepAngle: 270 } }
            ShapePath { fillColor: "transparent"; strokeColor: ring.ink; strokeWidth: ring.thick; capStyle: ShapePath.FlatCap; PathAngleArc { centerX: 300; centerY: 300; radiusX: ring.r; radiusY: ring.r; startAngle: 135; sweepAngle: 270 * Math.min(1, ring.value) } }
        }
    }
    component Line: CockpitText { property real base: 0; y: base - baselineOffset; anchors.horizontalCenter: parent.horizontalCenter }

    Item {
        x: root.width * 0.05
        y: (root.height - 600 * scale) / 2 - 24
        width: 600; height: 600
        scale: Math.min(root.height * 0.74, root.width * 0.46) / 600
        transformOrigin: Item.TopLeft

        Reveal {   // the scale around it
            width: 600; height: 600
            on: root.on
            rotation: -70 * (1 - t)
            scale: 1.25 - 0.25 * t
            Shape {
                anchors.fill: parent
                opacity: 0.75
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.drawing; strokeWidth: 1.6
                    PathSvg {
                        path: {
                            let s = ""
                            for (let i = 0; i <= 60; i++) {
                                const a = (135 + i * 4.5) * Math.PI / 180, l = i % 5 ? 8 : 17, c = Math.cos(a), n = Math.sin(a)
                                s += "M" + (300 + 282 * c) + " " + (300 + 282 * n) + "L" + (300 + (282 + l) * c) + " " + (300 + (282 + l) * n)
                            }
                            return s
                        }
                    }
                }
            }
        }
        Ring { from: 120; wait: 60; r: 256; thick: 20; ink: Theme.hot; value: root.info.battery.f }
        Ring { from: -150; wait: 120; r: 222; value: root.info.memory.f }
        Ring { from: 170; wait: 180; r: 200; value: root.info.disk.f }
        Reveal {
            width: 600; height: 600
            on: root.on
            wait: 120
            scale: 1.25 - 0.25 * t
            Line { base: 318; text: root.info.time; weight: Font.DemiBold; font { pixelSize: 112; variableAxes: ({ "wght": 600, "wdth": 88 }) } }
            Line { base: 362; text: root.info.battery.short; font.pixelSize: 23 }
            Line { base: 392; text: root.info.day; font.pixelSize: 19; opacity: 0.85 }
            Line { base: 470; text: root.info.memory.short; font.pixelSize: 19 }
            Line { base: 500; text: root.info.disk.short; font.pixelSize: 19 }
        }
    }

    Column {
        id: list
        x: root.width * 0.95 - width
        y: root.height * 0.15
        width: Math.min(root.width * 0.38, 470)
        spacing: 10
        Repeater {
            model: root.info.cards
            Reveal {
                id: card
                required property var modelData
                required property int index
                readonly property bool hot: modelData.state === "needs"
                readonly property color tone: hot ? Theme.hot : Theme.drawing
                readonly property color deep: Qt.darker(Theme.ground, 1.3)
                on: root.on
                wait: 120 + index * 70
                width: list.width
                height: 88
                transform: Translate { x: 60 * (1 - card.t) }
                Rectangle {
                    anchors.fill: parent
                    opacity: 0.9
                    topLeftRadius: Math.min(20, Theme.corners[0]); topRightRadius: Math.min(20, Theme.corners[1]); bottomRightRadius: Math.min(20, Theme.corners[2]); bottomLeftRadius: Math.min(20, Theme.corners[3])
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.tint(card.deep, Qt.alpha(card.tone, (card.hot ? 0.55 : 0.20) + (press.lit ? 0.12 : 0))) }
                        GradientStop { position: 1; color: Qt.tint(card.deep, Qt.alpha(card.tone, (card.hot ? 0.16 : 0.06) + (press.lit ? 0.12 : 0))) }
                    }
                }
                Column {
                    anchors { left: parent.left; leftMargin: 26; right: dot.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    CockpitText { width: parent.width; elide: Text.ElideRight; text: card.modelData.name; weight: Font.DemiBold; font { pixelSize: 21 } }
                    CockpitText { width: parent.width; elide: Text.ElideRight; text: card.modelData.text; font { pixelSize: 16 } color: Theme.over; opacity: 0.85 }
                }
                Rectangle { anchors.centerIn: dot; width: 27; height: 27; radius: 14; color: Theme.hot; opacity: 0.28; visible: card.hot }
                Rectangle { id: dot; anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } width: 11; height: 11; radius: 6; color: card.hot ? Theme.hot : card.modelData.state === "working" ? Theme.agent : Theme.over; opacity: card.hot || card.modelData.state === "working" ? 1 : 0.5 }
                Press { id: press; label: card.modelData.name + ", " + card.modelData.text; onPicked: root.info.pick(card.modelData) }
            }
        }
        CockpitText { visible: root.info.more > 0; text: root.info.more + " more in Orca"; font { pixelSize: 16 } color: Theme.over; opacity: 0.85; leftPadding: 26 }
    }
    Reveal {
        on: root.on
        wait: 380
        x: list.x
        y: root.height * 0.81 - height
        width: list.width
        height: say.height
        Say { id: say; room: parent.width; text: root.info.say }
    }
}
