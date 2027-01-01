pragma Singleton
import QtQuick
import Quickshell
import "../../core"
import "night.js" as N

// Is it after bedtime? Looked at when the minute changes: a long timer stands still while the laptop sleeps.
Singleton {
    id: root

    readonly property var opts: (Settings.module("personality") || { options: {} }).options
    readonly property string bedtime: opts.bedtime || "23:30"
    readonly property string wake: opts.wake || "07:00"
    property bool active: false
    property bool forced: false      // menu/IPC preview
    readonly property bool on: active || forced

    function update() {
        active = N.isNight(bedtime, wake, new Date())
    }
    onBedtimeChanged: update()
    onWakeChanged: update()

    SystemClock { precision: SystemClock.Minutes; onDateChanged: root.update() }
    Component.onCompleted: update()
}
