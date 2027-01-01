import QtQuick
import ".."

// How panels arrive, one way per world (Theme.shape): plates lock, a brush paints, parchment unrolls, a gold line is
// drawn, web is spun, a poster is slapped down. `style` keeps the sender: "materialize" for agents and quests,
// "unfurl" for messages, "slash" for the owner's panels, "none" for a plain fade. One-shot, never loops.
Item {
    id: root

    property string style: "slash"
    property bool shown: false
    readonly property real reveal: t * body.opacity   // 1 when fully shown
    readonly property bool animating: arrive.running || plain.running || out.running
    default property alias content: inner.data
    property real t: 0
    property real rise: 0             // comes up from this far below, and sinks back a little when it goes
    property real sink: 0
    property real rest: 0             // opacity while hidden; a hair above 0 keeps everything loaded on the graphics card
    readonly property int pad: 26                      // the material reaches this far outside (Frame.pad)
    readonly property bool slap: Theme.shape === "poster"

    onShownChanged: shown ? play() : hide()

    function play() {
        out.stop()
        if (style === "none") { t = 1; plain.restart(); return }
        body.opacity = 1; sink = 0
        arrive.restart()
        if (style !== "unfurl") Sounds.play("draw")
    }
    function hide() { arrive.stop(); plain.stop(); t = 1; out.restart() }

    Item {
        id: body
        x: -root.pad; y: -root.pad + root.rise * (Math.pow(1 - root.t, 3) + 0.5 * root.sink)
        width: root.width + 2 * root.pad
        height: root.height + 2 * root.pad
        opacity: root.rest
        rotation: arrive.running && root.slap ? -4 * (1 - root.t) : 0
        scale: arrive.running && root.slap ? 1.14 - 0.14 * root.t : 1
        layer.enabled: arrive.running && !root.slap
        layer.effect: ShaderEffect {
            property real p: root.t
            property real kind: ["suit", "wash", "parchment", "plates", "web"].indexOf(Theme.shape) < 0 ? 6 : ["suit", "wash", "parchment", "plates", "web"].indexOf(Theme.shape)
            property real pad: root.pad
            property size size: Qt.size(width, height)
            property color edge: root.style === "materialize" ? Theme.agent : Theme.you
            property color paper: root.style === "materialize" ? Theme.abyss : Theme.panel
            fragmentShader: "shaders/entrance.frag.qsb"
        }

        Item { id: inner; x: root.pad; y: root.pad; width: root.width; height: root.height }
    }

    NumberAnimation {
        id: arrive
        target: root; property: "t"; from: 0; to: 1
        duration: ({ suit: Theme.motion.materialize, wash: Theme.motion.brush, parchment: Theme.motion.unfurl, plates: Theme.motion.unfurl, web: Theme.motion.deflect, poster: Theme.motion.slash })[Theme.shape] || Theme.motion.swing
        easing.type: root.slap ? Easing.InQuad : Easing.Linear
    }
    NumberAnimation { id: plain; target: body; property: "opacity"; from: 0; to: 1; duration: Theme.motion.fade }
    ParallelAnimation {
        id: out
        NumberAnimation { target: body; property: "opacity"; to: root.rest; duration: Theme.motion.fade }
        NumberAnimation { target: root; property: "sink"; to: 1; duration: Theme.motion.fade; easing.type: Easing.InQuad }
    }
}
