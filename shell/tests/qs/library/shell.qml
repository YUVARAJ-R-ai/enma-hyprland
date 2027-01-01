import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/library"

// YouTube: a second search while the first one runs. Only the last words count, and stopping the first is no failure.
ShellRoot {
    QsTest { id: t }
    property int step: 0
    property string said: ""             // any complaint along the way
    property string seen: ""             // every answer that was ever on screen
    Connections { target: Library; function onTroubleChanged() { said += Library.trouble } function onAnswersChanged() { seen += Library.answers.map(a => a.title).join() } }
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) Library.search("slow")
            else if (step === 4) Library.search("rain")
            else if (step === 14) {
                t.check("tst_library_last_words_win", seen === "Rain" && !Library.searching, seen)
                t.check("tst_library_no_false_alarm", said === "", said)
                Library.search("none")
            } else if (step === 22) {
                t.check("tst_library_real_failure_is_said", Library.trouble !== "" && !Library.answers.length)
                tick.running = false
                t.done()
            }
        }
    }
}
