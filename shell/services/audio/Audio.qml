pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../../core"
import "audio.js" as A

// Speakers, microphones and the apps using them. PipeWire tells; nothing polls.
// `watching`: a page is open, so volumes are followed and the microphone may be listened to for its meter.
Singleton {
    id: root

    property bool watching: false
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var outputs: nodes.filter(n => !n.isStream && n.isSink)
    readonly property var inputs: nodes.filter(n => !n.isStream && !n.isSink)
    readonly property var playing: nodes.filter(n => n.type === PwNodeType.AudioOutStream)
    readonly property var recording: nodes.filter(n => n.type === PwNodeType.AudioInStream && appName(n) !== "cava")
    readonly property var output: Pipewire.defaultAudioSink
    readonly property var input: Pipewire.defaultAudioSource
    property var asleep: []              // switched off inside the sound card
    property real heard: 0               // the microphone's level, 0..1
    function label(n) { return A.name(n) }
    function appName(n) { const p = n.properties || {}; return p["application.name"] || n.description || n.name }
    function use(n) { if (n.isSink) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n }
    function wake(a) { waker.command = ["wpctl", "set-profile", String(a.device), String(a.profile)]; waker.running = true }

    // ---- earphones in, earphones out ----
    // The sound system remembers the last choice and lets it win over anything new, so a new device is chosen here.
    // Pulled out: the sound system goes back to the one used before by itself.
    readonly property bool follow: ((Settings.module("osd") || { options: {} }).options.follow) !== false
    property var seen: null              // names of the outputs; null: just started, so the last choice stays
    property var jack: null              // the laptop's own earphone jack
    readonly property string where: output ? A.kind(output.name, !!jack && jack.ears && output.name.startsWith(jack.sink)) : ""
    property string was: ""
    readonly property alias asked: waker.command
    readonly property alias moved: just.running   // the sound went somewhere else a moment ago
    function next() { const i = outputs.indexOf(output); if (outputs.length) use(outputs[(i + 1) % outputs.length]) }
    function route(index) {
        const own = jack ? outputs.find(n => n.name.startsWith(jack.sink)) : null
        if (own) { waker.command = ["wpctl", "set-route", String(own.id), String(index)]; waker.running = true }   // the output's number, not the card's
    }
    function look() {
        const now = outputs.map(n => n.name), name = A.plugged(seen, now)
        if (!jack && String(now) !== String(seen)) dump.running = true
        if (now.length || seen) seen = now
        if (follow && name) use(outputs.find(n => n.name === name))
    }
    function card(text) {
        const j = A.jack(text), old = jack
        if (!j) return
        jack = j
        if (!follow || !old || old.plugged === j.plugged) return
        const own = outputs.find(n => n.name.startsWith(j.sink))
        const to = j.plugged ? own : output === own ? outputs.filter(n => A.external(n.name)).pop() : null
        if (to) use(to)
    }
    onOutputsChanged: settle.restart()
    onWhereChanged: if (where) { if (was && was !== where) just.restart(); was = where }
    Timer { id: settle; interval: 700; onTriggered: root.look() }   // a device comes and goes a few times while it connects
    Timer { id: just; interval: 1500 }
    PwObjectTracker { objects: root.output ? [root.output] : [] }
    Connections {   // a loudness above 100% saved long ago must not hit the ears
        target: root.output ? root.output.audio : null
        function onVolumesChanged() { if (just.running && root.output.audio.volume > 1) root.output.audio.volume = 1 }
    }
    // Only this one card, and it writes only when something about it changes.
    // shortcut: it ends if PipeWire itself restarts; the jack is watched again after the next start of the desktop
    Process {
        command: [Paths.pwDump, "-m", root.jack ? root.jack.card : ""]
        running: root.jack !== null
        stdout: SplitParser { splitMarker: "\n]"; onRead: t => root.card(t + "\n]") }
    }

    onWatchingChanged: if (watching) dump.running = true; else heard = 0
    PwObjectTracker { objects: root.watching ? root.nodes : [] }
    Process { id: dump; command: [Paths.pwDump]; stdout: StdioCollector { onStreamFinished: { root.asleep = A.asleep(text); root.card(text) } } }
    Process { id: waker; onExited: later.restart() }
    Timer { id: later; interval: 500; onTriggered: dump.running = true }   // the card needs a moment

    // The level meter: cava on the chosen microphone, only while a page shows it (two bars: cava refuses one). Nothing is recorded or kept.
    readonly property string ear: watching && input && input.audio && !input.audio.muted && /^[\w.:-]+$/.test(input.name) ? input.name : ""
    onEarChanged: { heard = 0; meter.running = false; if (ear) Qt.callLater(() => { meter.running = root.ear !== "" }) }
    Process {
        id: meter
        command: ["sh", "-c", 'mkdir -p "$1" && printf "[general]\\nbars=2\\nframerate=20\\nautosens=0\\nsensitivity=2000\\n[input]\\nmethod=pipewire\\nsource=%s\\n[output]\\nmethod=raw\\nraw_target=/dev/stdout\\ndata_format=ascii\\nascii_max_range=100\\nchannels=mono\\n" "$2" > "$1/mic.conf" && exec env XDG_CONFIG_HOME="$1" "$3" -p "$1/mic.conf"', "sh", Paths.runtime, root.ear, Paths.cava]
        stdout: SplitParser { onRead: line => { const v = Math.max(...line.split(";").map(x => parseInt(x) || 0)); root.heard = Math.sqrt(Math.min(1, v / 100))   /* quiet speech shows too */ } }
    }
}
