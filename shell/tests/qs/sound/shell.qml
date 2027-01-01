import QtQuick
import Quickshell
import Quickshell.Io
import "./lib"

// Earphones in and out on a real (private, pretend) PipeWire: the sound and what is playing must follow.
ShellRoot {
    id: root
    readonly property string speakers: "alsa_output.pci-0.analog-stereo"
    readonly property string usb: "alsa_output.usb-Adapter-00.analog-stereo"
    readonly property string buds: "bluez_output.AA_BB.1"
    readonly property var audio: use.item ? use.item.audio : null
    readonly property string now: audio && audio.output ? audio.output.name : ""
    property string playing: ""
    property int step: -1
    property int waited: 0
    // [name, what to do, what must be true then]
    readonly property var steps: [
        ["starts_where_it_was", () => {}, () => now === speakers && audio.outputs.length === 2 && audio.seen !== null],
        ["usb_earphones_take_the_sound", () => run("in", usb), () => now === usb && audio.where === "Earphones"],
        ["never_louder_than_full", () => {}, () => audio.output.audio.volume > 0 && audio.output.audio.volume <= 1],
        ["the_song_follows", () => {}, () => playing === usb],
        ["pulled_out_goes_back", () => run("out", usb), () => now === speakers],
        ["the_song_comes_back", () => {}, () => playing === speakers],
        ["plugged_in_again", () => run("in", usb), () => now === usb],
        ["by_hand_to_the_speakers", () => audio.use(audio.outputs.find(n => n.name === speakers)), () => now === speakers],
        ["bluetooth_wins_after_a_choice_by_hand", () => run("in", buds), () => now === buds && audio.where === "Bluetooth"],
        ["the_jack_takes_it", () => file("touch"), () => now === speakers && audio.where === "Earphones"],
        ["speaker_by_hand_names_the_output", () => audio.route(2), () => audio.asked.join(" ") === "wpctl set-route " + audio.outputs.find(n => n.name === speakers).id + " 2"],
        ["jack_out_goes_to_connected_ones", () => file("rm"), () => now !== speakers && audio.where !== "Speakers"],
        ["next_goes_round", () => { root.from = now; audio.next() }, () => now !== root.from]
    ]
    property string from: ""
    function run(what, name) { doer.command = ["./sound.sh", what, name]; doer.running = true }
    function file(cmd) { doer.command = [cmd, Quickshell.env("OS_RISE_TMP") + "/jack"]; doer.running = true }
    function go(i) { step = i; waited = 0; if (i < steps.length) steps[i][1](); else { t.done(); } }

    QsTest { id: t }
    Process { id: doer; workingDirectory: Quickshell.shellDir }
    Process {
        running: true
        workingDirectory: Quickshell.shellDir
        command: ["./sound.sh", "start"]
        stdout: SplitParser { onRead: l => {
            if (l === "missing") { t.check("tst_sound_skipped_no_pipewire_here", true); t.done() }
            else if (l === "ready") { use.source = "Use.qml"; root.go(0) }
        } }
    }
    Loader { id: use }
    Process { id: who; workingDirectory: Quickshell.shellDir; command: ["./sound.sh", "playing"]; stdout: StdioCollector { onStreamFinished: root.playing = text.trim() } }
    Timer {
        interval: 250; running: root.step >= 0 && root.step < root.steps.length; repeat: true
        onTriggered: {
            who.running = true
            const s = root.steps[root.step], ok = s[2]()
            if (!ok && ++root.waited < 16) return
            t.check("tst_sound_" + s[0], ok, "sound at " + root.now + ", song at " + root.playing + ", jack " + JSON.stringify(root.audio.jack))
            root.go(root.step + 1)
        }
    }
}
