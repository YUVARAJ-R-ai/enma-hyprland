import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import "frames.js" as F

// Window frames of the world (design section 5): a one-shot flourish when a window opens, and the landing
// place while one is dragged. Every surface here is click-through and exists only while it plays.
Scope {
    id: root

    readonly property string moduleId: "frames"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    // How windows arrive: the owner's pick, else the world's (modules/motion).
    readonly property string arrival: {
        const v = (Settings.module("motion") || {}).variant
        return v && v !== "world" ? v : (Worlds.world.motion || "snap")
    }
    property var playing: []          // [{ key, r }]
    property var waiting: []          // addresses that opened; their size arrives with the next client list

    function shownWorkspaces() { return Hyprland.monitors.values.map(m => m.activeWorkspace ? m.activeWorkspace.id : 0) }
    function screenAt(r) {
        const x = r.x + r.w / 2, y = r.y + r.h / 2
        return Quickshell.screens.find(s => x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height) || null
    }
    function opened(clients) {
        const shown = shownWorkspaces(), next = playing.slice()
        waiting.forEach(address => {
            const r = F.opening(clients.find(c => c.address === address), shown, next.length)
            if (r && screenAt(r)) next.push({ key: address, r: r })
        })
        waiting = []
        playing = next
    }
    function done(key) { playing = playing.filter(p => p.key !== key) }

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "openwindow" && root.opts.opening && !drag.on) {
                root.waiting.push("0x" + ev.data.split(",")[0])
                clients.running = true
            } else if (ev.name === "changefloatingmode") {
                drag.floated(ev.data.endsWith(",1"))
            }
        }
    }
    Process {
        id: clients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.opened(JSON.parse(text)) } catch (e) { root.waiting = [] } }
        }
    }

    Variants {
        model: root.playing
        PanelWindow {
            id: win
            required property var modelData
            readonly property var r: modelData.r
            screen: root.screenAt(r)
            anchors { left: true; top: true }
            // qmllint disable
            margins { left: r.x - screen.x - flourish.out; top: r.y - screen.y - flourish.out }
            // qmllint enable
            implicitWidth: r.w + 2 * flourish.out
            implicitHeight: r.h + 2 * flourish.out
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "os-rise-frames"

            Flourish {
                id: flourish
                x: out; y: out
                width: win.r.w; height: win.r.h
                late: root.arrival !== "snap"
                onFinished: root.done(win.modelData.key)
                Component.onCompleted: play()
            }
        }
    }

    // Hyprland never announces a drag, but two things coincide: Super+button (bindn ... os-rise:drag) and a tiled
    // window turning floating. The pointer is read only from then until the button is let go.
    QtObject {
        id: drag
        property bool held: false
        property double floatedAt: 0
        property bool on: false
        property var tiles: null
        property var place: null

        function begin() { held = true; if (Date.now() - floatedAt < 200) start() }
        function floated(yes) {
            if (!yes) return end()
            floatedAt = Date.now()
            if (held) start()
        }
        function start() { if (root.opts.landing) { tiles = null; on = true } }
        function end() { on = false; place = null; floatedAt = 0 }
        function heard(text) {
            let v
            try { v = JSON.parse(text) } catch (e) { return }
            if (!on) return
            if (Array.isArray(v)) { tiles = v; return }
            const p = tiles && F.landing(tiles, root.shownWorkspaces(), v, 14)
            if (!F.same(p, place)) place = p
        }
    }
    Shortcut { name: "drag"; description: "Tells the cockpit a window drag began (bound to Super + left button)"; onPressed: drag.begin(); onReleased: { drag.held = false; drag.end() } }

    Process {
        running: drag.on
        command: [Paths.python, Registry.root + "/modules/frames/pointer.py"]
        stdout: SplitParser { onRead: line => drag.heard(line) }
    }

    PanelWindow {
        id: land
        readonly property var at: drag.place ? root.screenAt(drag.place) : null
        onAtChanged: if (at) screen = at
        visible: drag.on || landing.active
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "os-rise-landing"
        Landing {
            id: landing
            anchors.fill: parent
            place: drag.place ? { x: drag.place.x - land.screen.x, y: drag.place.y - land.screen.y, w: drag.place.w, h: drag.place.h } : null
        }
    }
}
