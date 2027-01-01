import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./modules/gate"

// The Gate's face: the picture loads only while locked and unloads on unlock; the password goes through
// real PAM (test-only pam_deny and pam_permit services: never the owner's account); kanji of the day.
// A missing look or missing pictures must leave a password field that works. The night look: its seven designs go round,
// a wrong password scares and gives the field back at once, and it comes to rest when nobody is there.
ShellRoot {
    QsTest { id: t }
    property bool gotUnlock: false
    property bool viaPw: false
    FileView { id: seed; path: Settings.path; atomicWrites: true; printErrors: false }
    function opts(service) { seed.setText(JSON.stringify({ version: 1, modules: { gate: { options: { pamService: service, pamDir: Quickshell.shellDir + "/pam", fingerprint: true, fpService: "fp-deny", scareSound: false, design: "eye" } } } })) }
    Painting { id: lost; width: 640; height: 400; picture: "file:///nowhere/john.jpg"; order: "file:///nowhere/john-order.png"; mark: "忍" }
    GateContent { id: g; width: 1280; height: 800; asyncScene: false; onUnlocked: v => { gotUnlock = true; viaPw = v } }
    GateContent { id: n; width: 1280; height: 800; asyncScene: false; look: "NightFace.qml" }
    property var seen: []
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) {
                opts("fp-deny")
            } else if (step === 4) {
                t.check("tst_gate_scene_unloaded_when_open", g.sceneStatus === Loader.Null)
                t.check("tst_gate_kanji_of_day", g.daily.k.length === 1)
                g.locked = true
                n.locked = true
            } else if (step === 25) {
                t.check("tst_gate_scene_loads_locked", g.sceneStatus === Loader.Ready, "status=" + g.sceneStatus)
                t.check("tst_gate_lost_picture_falls_back", !lost.personal && lost.loaded && lost.sm > 0.5, "sm=" + lost.sm)
                g.submit("anything")
                t.check("tst_night_look_up", n.night && n.picture.ok && n.picture.design === "eye", "design=" + (n.picture ? n.picture.design : "none"))
                for (let i = 0; i < 4; i++) { n.changeLook(1); seen.push(n.picture.design) }
                t.check("tst_night_designs_go_round_without_picture", seen.join() === "horizon,corridor,thing,eye", seen.join())   // no lock picture here
                n.submit("anything")
            } else if (step === 60) {
                t.check("tst_gate_no_finger_saved_shows", g.finger === "none" && n.finger === "none", g.finger + " " + n.finger)
                t.check("tst_night_wrong_password", n.fails === 1 && !n.busy && n.typed === 0 && n.note.indexOf("Wrong password") === 0, "fails=" + n.fails + " note=" + n.note)
                n.locked = false
                t.check("tst_gate_wrong_password_stays_locked", !gotUnlock && !g.busy && g.status.indexOf("Wrong password") === 0, "status=" + g.status)
                g.look = "NoSuchLook.qml"
                opts("gate-test")
            } else if (step === 64) {
                t.check("tst_gate_broken_look", g.sceneStatus === Loader.Error)
                g.submit("anything")
            } else if (step === 74) {
                t.check("tst_gate_pam_unlocks", gotUnlock && viaPw, "status=" + g.status)
                t.check("tst_gate_fingerprint_gives_up", g.fpTries === 3 && !g.fpActive, "tries=" + g.fpTries)
                gotUnlock = false
                g.answerMs = 600
                opts("never-answers")
            } else if (step === 78) {
                g.submit("anything")
            } else if (step === 81) {
                t.check("tst_gate_waits_for_answer", g.busy && !gotUnlock)
            } else if (step === 92) {
                t.check("tst_gate_no_answer_gives_field_back", !g.busy && !gotUnlock && g.status.indexOf("no answer") !== -1, "status=" + g.status)
                opts("gate-test")
            } else if (step === 96) {
                g.submit("anything")
            } else if (step === 104) {
                t.check("tst_gate_unlocks_after_no_answer", gotUnlock, "status=" + g.status)
                g.locked = false
            } else if (step === 108) {
                t.check("tst_gate_scene_unloads", g.sceneStatus === Loader.Null)
                tick.running = false
                t.done()
            }
        }
    }
}
