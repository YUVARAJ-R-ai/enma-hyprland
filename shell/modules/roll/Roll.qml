import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import "roll.js" as R

// Keyboard window moves (os-rise:roll-l/r/u/d, bound by the Nix module when rollBinds is on):
// capture one frame, move the window with Hyprland's move animation off, roll the frame to the
// new slot, then restore the exact animation line. Mouse drags keep the plain curve.
PanelWindow {
    id: win

    readonly property string moduleId: "roll"
    property string dir: ""
    property var from: null
    property string restore: ""

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.active
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-roll"

    RollContent { id: content; anchors.fill: parent }

    function start(d) {
        if (content.style === "off" || !Paths.inHyprland || before.running || mover.running) {
            Quickshell.execDetached(["hyprctl", "dispatch", "movewindow", d])
            return
        }
        dir = d
        before.running = true
    }

    Process {
        id: before
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.from = R.rect(text)
                content.capture.captureSource = ToplevelManager.activeToplevel
                content.capture.captureFrame()
                anims.running = true
            }
        }
    }
    Process {
        id: anims
        command: ["hyprctl", "animations", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.restore = R.windowsMove(text)
                const batch = R.moveBatch(win.dir, win.restore)
                mover.command = batch ? ["hyprctl", "--batch", batch] : ["hyprctl", "dispatch", "movewindow", win.dir]
                mover.running = true
            }
        }
    }
    Process { id: mover; onRunningChanged: if (!running) after.running = true }
    Process {
        id: after
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector { onStreamFinished: content.play(win.from, R.rect(text)) }
    }

    Shortcut { name: "roll-l"; description: "Move window left (roll)"; onPressed: win.start("l") }
    Shortcut { name: "roll-r"; description: "Move window right (roll)"; onPressed: win.start("r") }
    Shortcut { name: "roll-u"; description: "Move window up (roll)"; onPressed: win.start("u") }
    Shortcut { name: "roll-d"; description: "Move window down (roll)"; onPressed: win.start("d") }
}
