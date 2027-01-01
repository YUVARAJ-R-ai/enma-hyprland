import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import qs.core
import qs.services.audio
import "../../services/quick/quick.js" as Q

// Volume follows PipeWire events (no binds needed); brightness comes from the cockpit's
// brightness keys (os-rise:brightness-up/down), which also run brightnessctl.
PanelWindow {
    id: win

    readonly property string moduleId: "osd"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property var sink: Pipewire.defaultAudioSink
    property bool ready: false
    // The living shape shows levels itself; the popup is for when it is off or failed.
    readonly property bool shapeOn: (Registry.status.shape || {}).state === "ready"
    function show(kind, v, muted) {
        if (shapeOn) Bus.send("shape", "level", { name: kind === "brightness" ? "Brightness" : Audio.moved ? Audio.where : "Volume", value: v, muted: !!muted })
        else content.show(kind, v, muted)
    }

    anchors.bottom: true
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight + 40
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.active
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-osd"

    OsdContent { id: content; y: 0 }

    PwObjectTracker { objects: win.sink ? [win.sink] : [] }
    Connections {
        target: win.sink ? win.sink.audio : null
        function onVolumesChanged() { if (win.ready) win.show("volume", win.sink.audio.volume, win.sink.audio.muted) }
        function onMutedChanged() { if (win.ready) win.show("volume", win.sink.audio.volume, win.sink.audio.muted) }
    }
    Connections { target: Audio; function onMovedChanged() { if (Audio.moved && win.ready && win.sink && win.sink.audio) win.show("volume", win.sink.audio.volume, win.sink.audio.muted) } }   // "Earphones 60%"
    Timer { interval: 2000; running: true; onTriggered: win.ready = true }   // ignore the startup values

    function brightness(dir) {
        reader.command = ["sh", "-c", '"$2" set "$1" >/dev/null; "$2" -m', "sh", (win.opts.step || 5) + "%" + (dir > 0 ? "+" : "-"), Paths.brightnessctl]
        reader.running = true
    }
    Process {
        id: reader
        stdout: StdioCollector { onStreamFinished: { const v = Q.brightness(text); if (v !== null) win.show("brightness", v, false) } }
    }

    Shortcut { name: "brightness-up"; description: "Brightness up"; onPressed: win.brightness(1) }
    Shortcut { name: "brightness-down"; description: "Brightness down"; onPressed: win.brightness(-1) }
    IpcHandler {
        target: "osd"
        function brightness(dir: string): string { win.brightness(dir === "down" ? -1 : 1); return "ok" }
        function level(kind: string, value: real): string { win.show(kind, value, false); return "ok" }
    }
}
