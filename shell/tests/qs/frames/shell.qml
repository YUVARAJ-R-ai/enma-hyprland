import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/frames"

// A flourish plays once and is over within 300 ms; the landing light shows, moves and goes out.
ShellRoot {
    id: root
    property int ends: 0
    property int step: 0
    QsTest { id: t }
    Flourish { id: f; width: 900; height: 600; onFinished: root.ends++ }
    Landing { id: l; width: 1920; height: 1200 }
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            root.step++
            if (root.step === 1) {
                f.play()
                t.check("tst_frames_budget", Theme.motion.whisper <= 300)
                l.place = { x: 0, y: 0, w: 500, h: 600 }
            } else if (root.step === 4) {
                t.check("tst_landing_lights", l.active)
                l.place = { x: 500, y: 0, w: 500, h: 600 }
            } else if (root.step === 6) {
                t.check("tst_frames_once", root.ends === 1 && f.t === 1, root.ends + " " + f.t)
                l.place = null
            } else if (root.step === 9) {
                t.check("tst_landing_goes_out", !l.active)
                t.check("tst_frames_every_shape", ["suit", "wash", "parchment", "plates", "web", "poster", "ink"].every(s => f.looks[s].length === 3))
                running = false
                t.done()
            }
        }
    }
}
