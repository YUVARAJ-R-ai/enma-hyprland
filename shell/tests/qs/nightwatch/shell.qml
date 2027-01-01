import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/night"
import "./services/notifs"
import "./modules/nightwatch"

// After bedtime: shader with the chosen warmth, frost, one comment; at morning: shader cleared.
ShellRoot {
    QsTest { id: t }
    // Tests run at any hour; past bedtime (23:30) the real clock would turn Night on.
    Component.onCompleted: Night.active = false
    property var cmds: []
    NightContent { id: n; width: 800; height: 600; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")) }
    Timer {
        interval: 300; running: true
        onTriggered: {
            const before = Notifs.history.length
            Night.forced = true
            t.check("tst_night_shader_applied", cmds.some(c => c.indexOf("screen_shader") !== -1 && c.indexOf("nightwatch.frag") !== -1), cmds.join(" | "))
            t.check("tst_night_warmth_in_shader", n.shaderSource().indexOf("vec3(1.0, 0.750, 0.400) * 1.000") !== -1, n.shaderSource())
            t.check("tst_night_one_comment", Notifs.history.length === before + 1 && Notifs.history[0].appName === "Night watch")
            Night.forced = false
            t.check("tst_night_cleared", cmds[cmds.length - 1].indexOf("[[EMPTY]]") !== -1)
            Night.forced = true
            t.check("tst_night_comment_again_next_night", Notifs.history.length === before + 2)
            t.done()
        }
    }
}
