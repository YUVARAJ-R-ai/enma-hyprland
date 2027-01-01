import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"

ShellRoot {
    QsTest { id: t }
    property int step: 0
    Process {
        id: writer
        command: ["sh", "-c", 'printf \'{"modules":{"good":{"options":{"flag":true}}}}\' > "$1.tmp" && mv "$1.tmp" "$1"', "sh", Settings.path]
    }
    FileView { id: raw; path: Settings.path; blockLoading: true; printErrors: false }
    Timer {
        id: tick; interval: 400; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) {
                t.check("tst_settings_missing_defaults", Settings.module("good").options.flag === false)
                writer.running = true
            } else if (step === 4) {
                t.check("tst_settings_created_later", Settings.module("good").options.flag === true, JSON.stringify(Settings.module("good")))
                Settings.save({ modules: { good: { options: { flag: false } } } })
                t.check("tst_save_applies_instantly", Settings.module("good").options.flag === false)
            } else if (step === 6) {
                raw.reload()
                const back = JSON.parse(raw.text())
                t.check("tst_save_written_atomically", back.version === 1 && back.modules.good.options.flag === false, raw.text())
                t.check("tst_save_still_false_after_watch", Settings.module("good").options.flag === false)
                tick.running = false
                t.done()
            }
        }
    }
}
