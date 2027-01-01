pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "pomodoro.js" as P

// The Pomodoro clock. It counts to a time of day, so a restart of the cockpit loses nothing.
// Between changes it wakes once a minute; every second only while somebody looks (watched).
Singleton {
    id: root

    readonly property var opts: (Settings.module("pomodoro") || { options: {} }).options
    function whole(v, d, max) { return Number.isInteger(v) && v > 0 ? Math.min(v, max) : d }
    readonly property var conf: ({ focus: whole(opts.focus, 25, 180), short: whole(opts.short, 5, 180), long: whole(opts.long, 15, 180), rounds: whole(opts.rounds, 4, 12) })
    property var state: P.fresh(conf, "")
    property bool ready: false
    property bool watched: false
    property double now: Date.now()

    readonly property bool on: state.on
    readonly property bool running: state.run
    readonly property bool focusing: on && running && state.phase === "focus"
    readonly property bool holding: focusing && opts.hold !== false   // messages wait for the break
    readonly property string name: P.NAME[state.phase]
    readonly property string clock: P.clock(on ? P.left(state, now) : P.length("focus", conf))
    readonly property var line: P.line(state, now)
    signal changed()                  // the owner did something: show it for a moment
    signal ended(string phase)        // it ran to its end; state is already the next one

    function day() { return Qt.formatDate(new Date(), "yyyy-MM-dd") }
    function put(s) { now = Date.now(); state = s; store.setText(JSON.stringify(s) + "\n"); arm() }
    function toggle() { if (ready) { put(P.toggle(state, conf, Date.now())); changed() } }
    function skip() { if (ready && on) { put(P.toggle(P.next(state, conf, false, day()), conf, Date.now())); changed() } }
    function add(minutes) { if (ready && on) { put(P.add(state, minutes * P.MIN, Date.now())); changed() } }
    function stop() { if (ready) { put(P.fresh(conf, day(), state.day === day() ? state.done : 0)); changed() } }

    function arm() {
        now = Date.now()
        beat.stop()
        if (!state.run) return
        const l = P.left(state, now), step = watched ? 1000 : P.MIN
        if (l > 0) { beat.interval = l % step || step; beat.start(); return }
        const phase = state.phase
        put(P.next(state, conf, true, day()))
        ended(phase)
        if (opts.sound !== false) Quickshell.execDetached(["pw-play", "/run/current-system/sw/share/sounds/freedesktop/stereo/" + (phase === "focus" ? "complete" : "alarm-clock-elapsed") + ".oga"])
    }
    onWatchedChanged: arm()
    Timer { id: beat; onTriggered: root.arm() }   // one-shot: set again for the next minute, or second

    FileView {
        id: store
        path: Paths.state + "/pomodoro.json"
        atomicWrites: true
        printErrors: false
        onLoaded: { let s = null; try { s = JSON.parse(text()) } catch (e) {} root.begin(s) }
        onLoadFailed: root.begin(null)
    }
    function begin(saved) { if (ready) return; state = P.load(saved, conf, Date.now(), day()); ready = true; arm() }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", Paths.state])
}
