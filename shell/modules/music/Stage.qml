import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.core
import "sound.js" as Sound

// The world's scene: one full-screen shader fed by cava. Nothing runs unless `playing`: then cava and a frame clock,
// and after a pause the clock runs on for a moment while the scene comes to rest.
Item {
    id: st

    property bool playing: false
    property bool empty: false       // no player at all: the ink of the last beats goes too
    property real progress: 0
    property real reveal: 1
    readonly property var place: Sound.stage(Worlds.world.music, Worlds.url("image"), width / Math.max(1, height))
    readonly property bool ready: image.status === Image.Ready && depth.status === Image.Ready
    readonly property bool lowBattery: UPower.onBattery && UPower.displayDevice.ready && UPower.displayDevice.percentage < 0.2
    readonly property bool listening: playing && !lowBattery && ready
    property bool heard: false       // cava has sent something since it started
    property var goal: []            // the newest bars
    property var bars: []            // what is drawn, eased towards goal
    property var beats: []           // times of the last beats, newest first
    property var ear: Sound.start()
    property real now: 0
    signal frame()

    onListeningChanged: { heard = false; if (!listening) goal = [] }

    onEmptyChanged: if (empty) { beats = []; dropped = -99; fx.drop = 99; fx.agesA = fx.agesB = Qt.vector4d(99, 99, 99, 99) }

    Process {
        running: st.listening
        // cava drops example files in the config folder; this keeps them out of the owner's ~/.config
        command: ["env", "XDG_CONFIG_HOME=" + Paths.runtime, Paths.cava, "-p", Quickshell.shellDir + "/modules/music/cava.conf"]
        stdout: SplitParser {
            onRead: line => { const b = Sound.parse(line); if (b && st.listening) { st.goal = b; st.heard = true } }
        }
    }

    // rule-exception: R4 the sound itself moves the scene; runs only while the session is open and music is heard
    FrameAnimation {
        running: st.heard || fx.live > 0.004
        onTriggered: st.advance(Math.min(0.05, frameTime))
    }

    function advance(dt) {
        const out = []
        for (let i = 0; i < Sound.BARS; i++) {
            const a = bars[i] || 0, b = goal[i] || 0
            out.push(a + (b - a) * (1 - Math.exp(-dt / (b > a ? 0.03 : 0.13))))
        }
        bars = out
        now += dt * fx.live
        ear = Sound.step(ear, goal.length ? goal : out, dt)
        if (heard && ear.beat) { beats = [now].concat(beats).slice(0, 8); fx.count++ }
        if (heard && ear.drop) dropped = now
        fx.live = heard ? Math.min(1, fx.live + dt / 0.5) : Math.max(0, fx.live - dt / 0.7)
        fx.bass = (out[0] + out[1] + out[2] + out[3] + out[4]) / 5
        fx.treb = Sound.mean(out, 20, Sound.BARS)
        fx.flow += dt * fx.live * (0.35 + 2.1 * fx.bass)
        fx.t = now
        fx.drop = now - dropped
        const g = Sound.ages(beats, now)
        fx.agesA = Qt.vector4d(g[0], g[1], g[2], g[3])
        fx.agesB = Qt.vector4d(g[4], g[5], g[6], g[7])
        fx.s0 = Qt.matrix4x4(...out.slice(0, 16))
        fx.s1 = Qt.matrix4x4(...out.slice(16, 32))
        frame()
    }
    property real dropped: -99

    Image { id: image; source: Worlds.url("image"); visible: false; asynchronous: true }
    Image { id: depth; source: Worlds.url("depth"); visible: false; asynchronous: true }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: st.ready
        blending: false
        property var image: image
        property var depthMap: depth
        property real t: 0
        property real flow: 3
        property real pr: st.progress
        property real bass: 0
        property real treb: 0
        property real live: 0
        property real reveal: st.reveal
        property real aspect: width / Math.max(1, height)
        property real px: 1 / Math.max(1, height)
        property real count: 0
        property real drop: 99
        property vector4d at: Qt.vector4d(st.place.x, st.place.y, st.place.r, st.place.tone)
        property vector4d cut: Qt.vector4d(st.place.cut[0], st.place.cut[1], st.place.dim, 0)
        property vector4d agesA: Qt.vector4d(99, 99, 99, 99)
        property vector4d agesB: Qt.vector4d(99, 99, 99, 99)
        property matrix4x4 s0: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        property matrix4x4 s1: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        property color ground: Theme.ground
        property color drawing: Theme.drawing
        property color hot: Theme.hot
        property color accent: Theme.accent
        property color over: Theme.over
        fragmentShader: Qt.resolvedUrl("shaders/" + st.place.scene + ".frag.qsb")
    }
}
