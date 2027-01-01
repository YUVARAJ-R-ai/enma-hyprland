pragma Singleton
import QtQuick
import Quickshell
import "../../core"
import "../hypr"
import "../flightlog"
import "focus.js" as F

// Focus tracking (spec 5.9), automatic, from the window in front. Drift is noted in the Flight Log, never blocked.
Singleton {
    id: root

    readonly property var opts: (Settings.module("personality") || { options: {} }).options
    readonly property var rules: ({
        work: Array.isArray(opts.workApps) ? opts.workApps : F.DEFAULT_RULES.work,
        drift: Array.isArray(opts.driftSites) ? opts.driftSites : F.DEFAULT_RULES.drift
    })
    property string state: "neutral"
    property string label: ""
    readonly property bool focused: state === "focus"
    signal stateChangedTo(string kind, string label)

    function observe(cls, title) {
        const w = { cls: cls, title: title }
        const k = F.classify(w, rules), l = k === "drift" ? F.driftLabel(w, rules) : ""
        if (k !== state || l !== label) {
            state = k; label = l
            if (k === "drift") FlightLog.log("drift", l, {})
            stateChangedTo(k, l)
        }
    }

    Connections { target: Hypr; function onActiveWindowChanged(cls, title) { root.observe(cls, title) } }
}
