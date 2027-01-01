import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/screens"

// A projector's visit, with made-up answers from Hyprland; no command is run.
ShellRoot {
    id: root
    property var ran: []
    property int asked: 0
    readonly property var lap: ({ id: 0, name: "eDP-1", make: "A", model: "B", serial: "", width: 1920, height: 1200, refreshRate: 60, scale: 1, disabled: false, mirrorOf: "none" })
    readonly property var pro: ({ id: 1, name: "HDMI-A-1", make: "Epson", model: "X", serial: "7", width: 1920, height: 1080, refreshRate: 60, scale: 1, disabled: false, mirrorOf: "none" })
    function see(...l) { ran = []; Screens.seen(JSON.stringify(l)) }
    function off(m) { return Object.assign({}, m, { disabled: true }) }
    QsTest { id: t }
    Connections { target: Screens; function onRan(l) { root.ran = l } function onArrived() { root.asked++ } }
    Timer {
        interval: 300; running: true
        onTriggered: {
            Screens.dryRun = true
            see(lap)
            t.check("tst_screens_alone_is_quiet", asked === 0 && ran.length === 0 && Screens.projector === null)
            see(lap, pro)
            t.check("tst_screens_projector_asks", asked === 1 && Screens.mode === "extend")
            Screens.choose("projector")
            t.check("tst_screens_projector_only_is_a_trial", ran[1] === "eDP-1,disable" && Screens.trial !== null && !Screens.pref(Screens.projector).mode, JSON.stringify(ran))
            see(off(lap), pro); Screens.undo()
            t.check("tst_screens_goes_back", ran[0] === "eDP-1,1920x1200@60.00,0x0,1" && ran[1].indexOf("HDMI-A-1,preferred") === 0 && Screens.trial === null, JSON.stringify(ran))
            see(lap, pro); Screens.choose("projector"); Screens.keep()
            t.check("tst_screens_kept_is_remembered", Screens.pref(Screens.projector).mode === "projector")
            see(off(lap), pro); see(off(lap))
            t.check("tst_screens_unplugged_lights_the_laptop", ran[0] === "eDP-1,1920x1200@60.00,0x0,1" && ran[1] === "HDMI-A-1,preferred,auto,1", JSON.stringify(ran))
            see(lap, pro)
            Screens.set(JSON.parse(JSON.stringify(Screens.laptop)), { scale: 1.25 }); Screens.keep()   // a copy, as a list row gives it
            t.check("tst_screens_saves_the_right_one", ran[0] === "eDP-1,1920x1200@60.00,0x0,1.25" && Screens.pref(Screens.projector).scale === undefined, JSON.stringify(ran))
            t.done()
        }
    }
}
