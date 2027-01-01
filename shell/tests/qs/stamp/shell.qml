import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/stamp"

// Seal Stamp content, isolated: plays the workspace kanji once, then goes idle (no redraw).
ShellRoot {
    QsTest { id: t }
    SealMark { id: mark; width: 400; height: 300 }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) {
                t.check("tst_stamp_idle_at_start", !mark.active && mark.opacity === 0)
                mark.play(-98)   // special workspace (scratchpad): no seal
                t.check("tst_stamp_skips_special", !mark.active, "glyph=" + mark.glyph)
                mark.play(2)
                t.check("tst_stamp_glyph", mark.glyph === "作", mark.glyph)
                t.check("tst_stamp_active", mark.active)
            } else if (step === 3) {
                mark.play(9)
                t.check("tst_stamp_number_fallback", mark.glyph === "9", mark.glyph)
            } else if (step === 3 + Math.ceil(Theme.motion.stamp / 100) + 2) {
                t.check("tst_stamp_idle_after", !mark.active && mark.opacity === 0, "active=" + mark.active + " opacity=" + mark.opacity)
                tick.running = false
                t.done()
            }
        }
    }
}
