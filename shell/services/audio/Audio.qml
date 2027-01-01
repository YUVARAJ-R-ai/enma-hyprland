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

    onWatchingChanged: if (watching) dump.running = true; else heard = 0
    PwObjectTracker { objects: root.watching ? root.nodes : [] }
    Process { id: dump; command: [Paths.pwDump]; stdout: StdioCollector { onStreamFinished: root.asleep = A.asleep(text) } }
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
