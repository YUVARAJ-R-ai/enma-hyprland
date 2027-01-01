import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services.pomodoro

// The Pomodoro's keys. Its countdown is on the living shape; the counting is in services/pomodoro.
Scope {
    readonly property string moduleId: "pomodoro"

    Shortcut { name: "pomodoro"; description: "Pomodoro: start or pause"; onPressed: Pomodoro.toggle() }
    Shortcut { name: "pomodoro-skip"; description: "Pomodoro: next round or break"; onPressed: Pomodoro.skip() }
    Shortcut { name: "pomodoro-more"; description: "Pomodoro: five minutes more"; onPressed: Pomodoro.add(5) }
    Shortcut { name: "pomodoro-less"; description: "Pomodoro: five minutes less"; onPressed: Pomodoro.add(-5) }
    Connections { target: Bus; function onRequest(target, action, arg) { if (target === "pomodoro" && action === "toggle") Pomodoro.toggle() } }
    IpcHandler {
        target: "pomodoro"
        function toggle(): string { Pomodoro.toggle(); return state() }
        function skip(): string { Pomodoro.skip(); return state() }
        function stop(): string { Pomodoro.stop(); return state() }
        function state(): string { return JSON.stringify({ phase: Pomodoro.name, running: Pomodoro.running, left: Pomodoro.clock, round: Pomodoro.state.round, today: Pomodoro.state.done }) }
    }
}
