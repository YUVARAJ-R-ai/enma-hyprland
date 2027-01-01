import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Switching worlds: Super+Shift+W (Super+Alt+D: dark or light), the command line, the menu, or `qs ipc call world <fn>`.
// Every app follows: once a world is on screen, the theme engine writes the files apps read (services/themes).
Scope {
    id: root
    readonly property string moduleId: "world"
    property bool again: false      // another world came while the engine was busy: only the last one counts
    signal applied(string id)

    function act(action, arg) {
        if (action === "next") return Worlds.next()
        if (action === "picture") return Worlds.nextPicture()
        if (action === "mode") return arg ? Worlds.setMode(String(arg)) : Worlds.flip()
        if (action === "set") return Worlds.choose(String(arg), 0)
        return false
    }
    function apply() {
        if (Settings.safeMode || !Worlds.started || Worlds.switching) return
        if (engine.running) { again = true; return }
        engine.world = Worlds.shown
        engine.command = [Paths.python, Paths.services + "/themes/os_rise_theme.py", "apply", Worlds.shown, "--picture", String(Worlds.picture), "--mode", Worlds.mode, "--live"]
        engine.running = true
    }

    Process {
        id: engine
        property string world: ""
        stderr: StdioCollector { id: complaints }
        onExited: code => {
            if (complaints.text.trim()) Log.warn("world", complaints.text.trim())
            if (root.again) { root.again = false; root.apply(); return }
            if (code !== 0) return
            root.applied(world)
            Bus.send("kitty", "sync")
        }
    }
    // By the clock: looked at when the hour changes. Minutes, because an hour-long timer stands still while the laptop sleeps. The key and the button still work until then.
    SystemClock { id: clock; precision: SystemClock.Minutes; onHoursChanged: root.hour() }
    readonly property bool auto: Worlds.opts.auto === true
    onAutoChanged: Qt.callLater(hour)    // setting the mode writes the settings this is read from
    function light(h) { const d = Worlds.opts.dayFrom, n = Worlds.opts.nightFrom; return d < n ? h >= d && h < n : h >= d || h < n }
    function hour() {
        if (!Worlds.started || Settings.safeMode) return
        if (auto) { const m = light(clock.hours) ? "light" : "dark"; if (m !== Worlds.targetMode) Worlds.setMode(m) }
        const now = new Date(), key = Qt.formatDate(now, "yyyy-MM-dd") + (Worlds.opts.change === "hourly" ? "T" + clock.hours : "")
        const old = seen; seen = key
        if (old && old !== key && (Worlds.opts.change === "hourly" || Worlds.opts.change === "daily")) Worlds.nextPicture()
    }
    property string seen: ""             // shortcut: a day that turns while the cockpit is off does not count, save it if missed
    Component.onCompleted: apply()
    Connections { target: Bus; function onRequest(target, action, arg) { if (target === "world") root.act(action, arg) } }
    Connections { target: Worlds; function onCommitted() { root.apply() } function onStartedChanged() { root.apply(); root.hour() } }
    // A pack installed from a terminal shows up at once. The folder must exist to be watched.
    Process { command: ["mkdir", "-p", Worlds.dir]; running: true; onExited: index.path = Worlds.dir + "/index.json" }
    FileView { id: index; watchChanges: true; printErrors: false; onFileChanged: { reload(); Worlds.load() } }

    Shortcut { name: "world"; description: "Next world"; onPressed: Worlds.next() }
    Shortcut { name: "picture"; description: "Next wallpaper in this world"; onPressed: Worlds.nextPicture() }
    Shortcut { name: "mode"; description: "Dark or light"; onPressed: Worlds.flip() }
    IpcHandler {
        target: "world"
        function next(): string { Worlds.next(); return Worlds.target }
        function picture(): string { Worlds.nextPicture(); return String(Worlds.targetPicture) }
        function mode(): string { Worlds.flip(); return Worlds.targetMode }
        function set(id: string): string { return Worlds.choose(id, 0) ? id : "unknown world " + id }
        function list(): string { return JSON.stringify(Worlds.ids.map(i => ({ id: i, name: Worlds.worlds[i].name, on: i === Worlds.shown }))) }
    }
}
