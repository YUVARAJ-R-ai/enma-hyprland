pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.services.media
import "sound.js" as Sound

// The full-screen music session: the world's scene, the song in big letters, and controls that leave when the mouse rests.
Item {
    id: root

    property real reveal: 1
    readonly property bool ready: stage.ready
    readonly property bool cavaWanted: stage.listening
    property bool awake: true
    property real drag: -1              // where the owner is dragging the song to; -1 = not dragging
    property real progress: 0
    property real seconds: 0
    readonly property real u: height / 1200
    readonly property bool parked: !Media.playing || drag >= 0   // controls stay
    readonly property var song: Media.present ? { title: Media.title, artist: Media.artist, art: Media.art, app: Media.app } : Media.last
    // The worlds' variable fonts, loaded from files, ignore font.weight; their axes work.
    readonly property var bold: ({ wght: 600 })
    readonly property var plain: ({ wght: 450 })
    // One Piece's hot is as dark as this stage: use the drawing's colour where hot would vanish.
    readonly property bool dim: Math.abs(light(Theme.hot) - light(Theme.ground)) < 0.1
    readonly property color glow: dim ? Theme.drawing : Theme.hot
    readonly property color glowInk: dim ? Theme.ground : Theme.hotFg
    signal closed()

    function light(c) { return 0.3 * c.r + 0.59 * c.g + 0.11 * c.b }

    function sync() { progress = Media.progress(); seconds = Media.position() }
    function wake() { awake = true; rest.restart() }
    function openApp(id, args) { Quickshell.execDetached([...DesktopEntries.byId(id).command, ...args]); closed() }
    function dragTo(p) { drag = Sound.seekAt(stage.place, p.x, p.y, width / height) }

    Component.onCompleted: { sync(); wake() }
    onParkedChanged: wake()
    Connections {
        target: Media
        function onPlayingChanged() { root.sync() }
        function onPlayerChanged() { root.sync() }
        function onTitleChanged() { root.sync(); arrive.restart() }
    }
    // Behind this scene nobody sees the wallpaper's transition: take the new world at once.
    Connections { target: Worlds; function onSwitchingChanged() { if (Worlds.switching) Qt.callLater(Worlds.commit) } }
    Timer { id: rest; interval: 2600; onTriggered: if (!root.parked && !panelHover.hovered) root.awake = false }
    // rule-exception: R4 the song's clock, once a second, only while the session is open and playing
    Timer { interval: 1000; repeat: true; running: Media.playing; onTriggered: root.sync() }

    focus: true
    Keys.onPressed: ev => {
        const step = { [Qt.Key_Left]: -5, [Qt.Key_Right]: 5 }[ev.key], loud = { [Qt.Key_Up]: 0.05, [Qt.Key_Down]: -0.05 }[ev.key]
        if (ev.key === Qt.Key_Escape) closed()
        else if (ev.key === Qt.Key_Space) Media.toggle()
        else if (step) Media.seekBy(step)
        else if (loud) Media.setVolume(Media.volume + loud)
        else return
        ev.accepted = true
        sync()
        wake()
    }

    Stage {
        id: stage
        anchors.fill: parent
        playing: Media.playing
        empty: !Media.present
        reveal: root.reveal
        progress: root.drag >= 0 ? root.drag : root.progress
        onFrame: if (Media.length > 0) root.progress = Media.progress()
    }

    MouseArea {   // the progress shape itself is the seek bar
        id: seek
        anchors.fill: parent
        hoverEnabled: true
        property bool over: false
        function place(m) { return { x: (m.x - width / 2) / height, y: m.y / height - 0.5 } }
        function at(m) { const p = place(m); return Media.canSeek && Sound.near(stage.place, p.x, p.y, width / height) }
        cursorShape: over ? Qt.PointingHandCursor : root.awake ? Qt.ArrowCursor : Qt.BlankCursor
        onPositionChanged: m => { root.wake(); if (root.drag >= 0) root.dragTo(place(m)); else over = at(m) }
        onPressed: m => { if (at(m)) root.dragTo(place(m)) }
        onReleased: { if (root.drag >= 0) { Media.seek(root.drag); root.sync() } root.drag = -1 }
        onCanceled: root.drag = -1

        Text {   // where in the song the mouse points
            textFormat: Text.PlainText
            visible: root.awake && seek.over || root.drag >= 0
            x: Math.max(8, Math.min(parent.width - width - 8, seek.mouseX + 18)); y: Math.max(8, seek.mouseY - height - 14)
            text: Sound.clock((root.drag >= 0 ? root.drag : Sound.seekAt(stage.place, (seek.mouseX - seek.width / 2) / seek.height, seek.mouseY / seek.height - 0.5, seek.width / seek.height)) * Media.length)
            color: Theme.over
            leftPadding: 12 * root.u; rightPadding: leftPadding; topPadding: 4 * root.u; bottomPadding: topPadding
            Rectangle { z: -1; anchors.fill: parent; radius: Theme.radius / 2; color: Theme.ground; opacity: 0.85 }
            font { family: Theme.fontTitle; pixelSize: 26 * root.u; weight: Font.DemiBold; variableAxes: root.bold }
        }
    }

    // ---- the song
    Row {
        id: song
        x: root.width * 0.05
        anchors { bottom: parent.bottom; bottomMargin: 118 * root.u }
        spacing: 34 * root.u
        opacity: 1
        ParallelAnimation {
            id: arrive
            NumberAnimation { target: song; property: "opacity"; from: 0; to: 1; duration: Theme.motion.swing }
            NumberAnimation { target: shift; property: "x"; from: -46; to: 0; duration: Theme.motion.materialize; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease.out }
        }
        transform: Translate { id: shift }

        ClippingRectangle {
            visible: cover.status === Image.Ready
            anchors.bottom: parent.bottom
            width: 190 * root.u; height: width
            radius: Theme.radius
            color: "transparent"
            Image {
                id: cover
                anchors.fill: parent
                source: root.song.art
                sourceSize { width: 400; height: 400 }
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors.bottom: parent.bottom
            width: root.width * 0.5
            Text {
                textFormat: Text.PlainText
                text: Media.present ? root.song.app : root.song.title ? "Last time" : ""
                visible: text !== ""
                color: Theme.over; opacity: 0.72
                font { family: Theme.fontRead; pixelSize: 23 * root.u; variableAxes: root.plain }
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: Media.present ? root.song.title : "Nothing is playing"
                readonly property int n: text.length
                color: Theme.over
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                lineHeight: 0.94
                font { family: Theme.fontTitle; pixelSize: (n > 44 ? 52 : n > 24 ? 68 : 96) * root.u; weight: Font.DemiBold; variableAxes: root.bold }
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                topPadding: 6 * root.u
                text: Media.present ? root.song.artist : root.song.title ? root.song.title + (root.song.artist ? " by " + root.song.artist : "") : "Put something on and this world will play along."
                visible: text !== ""
                color: Theme.over; opacity: 0.88
                elide: Text.ElideRight
                font { family: Theme.fontRead; pixelSize: 32 * root.u; variableAxes: root.plain }
            }
            Row {   // nothing playing: the ways to start
                visible: !Media.present
                topPadding: 26 * root.u
                spacing: 14 * root.u
                Repeater {
                    model: {
                        const pick = ids => ids.find(i => DesktopEntries.byId(i))
                        const spotify = pick(["spotify", "com.spotify.Client"]), web = pick(["google-chrome", "com.google.Chrome", "chromium-browser", "chromium", "firefox"])
                        return (spotify ? [{ name: "Open Spotify", app: spotify, args: [] }] : []).concat(web ? [{ name: "Open YouTube", app: web, args: ["https://www.youtube.com"] }] : [])
                    }
                    Rectangle {
                        id: door
                        required property var modelData
                        required property int index
                        width: label.implicitWidth + 52 * root.u; height: 62 * root.u
                        topLeftRadius: Theme.corners[0]; topRightRadius: Theme.corners[1]; bottomRightRadius: Theme.corners[2]; bottomLeftRadius: Theme.corners[3]
                        color: index === 0 ? root.glow : "transparent"
                        border { width: index === 0 ? 0 : 1.5; color: Theme.over }
                        scale: tap.pressed ? 0.96 : hov.hovered ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.motion.fade } }
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.name
                        Text { id: label; textFormat: Text.PlainText; anchors.centerIn: parent; text: door.modelData.name; color: door.index === 0 ? root.glowInk : Theme.over; font { family: Theme.fontRead; pixelSize: 25 * root.u; weight: Font.DemiBold; variableAxes: root.bold } }
                        HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: tap; onTapped: root.openApp(door.modelData.app, door.modelData.args) }
                    }
                }
            }
        }
    }

    // ---- controls
    Column {
        id: panel
        visible: opacity > 0
        opacity: root.awake && Media.present ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motion.snap } }
        anchors { right: parent.right; rightMargin: root.width * 0.05; bottom: parent.bottom; bottomMargin: 118 * root.u }
        spacing: 20 * root.u
        HoverHandler { id: panelHover; onHoveredChanged: root.wake() }

        Row {   // which player, when there is a choice
            id: players
            visible: Media.players.length > 1
            anchors.right: parent.right
            spacing: 22 * root.u
            Repeater {
                model: Media.players
                Text {
                    textFormat: Text.PlainText
                    id: who
                    required property var modelData
                    readonly property bool on: modelData === Media.player
                    text: modelData.identity
                    color: Theme.over; opacity: on ? 1 : 0.6
                    font { family: Theme.fontRead; pixelSize: 23 * root.u; weight: on ? Font.DemiBold : Font.Normal; variableAxes: on ? root.bold : root.plain }
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: text
                    Rectangle { visible: who.on; width: parent.width; height: 2; y: parent.height + 3; color: root.glow }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Media.chosen = who.modelData.dbusName }
                }
            }
        }
        Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            text: Sound.clock(root.drag >= 0 ? root.drag * Media.length : root.seconds) + (Media.length > 0 ? "  /  " + Sound.clock(Media.length) : "")
            color: Theme.over
            font { family: Theme.fontTitle; pixelSize: 34 * root.u; weight: Font.DemiBold; variableAxes: root.bold; features: { "tnum": 1 } }
        }
        Row {
            anchors.right: parent.right
            spacing: 18 * root.u
            RoundButton { anchors.verticalCenter: parent.verticalCenter; size: 60 * root.u; label: "Previous"; sign: "M5 5h2.4v14H5zM20 5v14L8.6 12z"; enabled: Media.present && Media.player.canGoPrevious; onClicked: Media.previous() }
            RoundButton { size: 96 * root.u; main: true; fill: root.glow; ink: root.glowInk; label: Media.playing ? "Pause" : "Play"; sign: Media.playing ? "M6 4h4.2v16H6zM13.8 4H18v16h-4.2z" : "M7 3.5v17L21 12z"; onClicked: Media.toggle() }
            RoundButton { anchors.verticalCenter: parent.verticalCenter; size: 60 * root.u; label: "Next"; sign: "M16.6 5H19v14h-2.4zM4 5l11.4 7L4 19z"; enabled: Media.present && Media.player.canGoNext; onClicked: Media.next() }
        }
        Item {   // volume
            visible: Media.canVolume
            anchors.right: parent.right
            width: 264 * root.u; height: 30 * root.u
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: "Volume"; color: Theme.over; opacity: 0.8; font { family: Theme.fontRead; pixelSize: 20 * root.u; variableAxes: root.plain } }
            Item {
                id: vol
                x: 92 * root.u; width: parent.width - x; height: parent.height
                Accessible.role: Accessible.Slider
                Accessible.name: "Volume"
                Rectangle { width: parent.width; height: 3; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: Theme.over; opacity: 0.35 }
                Rectangle { width: parent.width * Math.min(1, Media.volume); height: 5; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: root.glow }
                Rectangle { x: parent.width * Math.min(1, Media.volume) - width / 2; width: 16 * root.u; height: width; radius: width / 2; anchors.verticalCenter: parent.verticalCenter; color: Theme.over }
                MouseArea {
                    anchors { fill: parent; margins: -8 }
                    cursorShape: Qt.PointingHandCursor
                    onPressed: m => Media.setVolume((m.x - 8) / vol.width)
                    onPositionChanged: m => { if (pressed) Media.setVolume((m.x - 8) / vol.width) }
                }
            }
        }
    }
}
