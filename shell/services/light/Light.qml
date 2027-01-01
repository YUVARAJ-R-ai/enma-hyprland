pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "../quick/quick.js" as Q

// The screen's brightness, 0..1; -1 while unknown. Never below 5%: a black screen cannot be found again.
Singleton {
    id: root
    property real value: -1
    function read() { if (!reader.running) reader.running = true }
    function set(v) { value = Math.max(.05, v); if (!setter.running) setter.running = true }

    Process { id: reader; command: [Paths.brightnessctl, "-m"]; stdout: StdioCollector { onStreamFinished: { const v = Q.brightness(text); if (v !== null) root.value = v } } }
    Process {   // one at a time; the last value always wins
        id: setter
        property real sent: -1
        command: [Paths.brightnessctl, "set", Math.round(root.value * 100) + "%"]
        onStarted: sent = root.value
        onRunningChanged: if (!running && sent !== root.value) Qt.callLater(() => { setter.running = true })
    }
}
