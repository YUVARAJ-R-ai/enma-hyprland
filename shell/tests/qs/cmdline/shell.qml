import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/cmdline"

// Intents route to the right action (captured, never run): agent job, setting -> menu via Bus,
// power, clipboard (>), files (/), screenshot to an agent.
ShellRoot {
    QsTest { id: t }
    property var cmds: []
    property var bus: []
    Connections { target: Bus; function onRequest(target, action, arg) { bus.push(target + ":" + action + ":" + arg) } }
    CmdContent { id: c; width: 640; height: 400; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")) }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 2) {
                t.check("tst_cmd_empty_shows_hints", c.rows.length === c.hints.length && c.rows.length > 0)
                c.execute(c.rows[1])
                t.check("tst_cmd_hint_fills_prefix", c.query === "claude " && cmds.length === 0, c.query)
                c.query = "claude fix the failing test"
                t.check("tst_cmd_agent_intent", c.results.length === 1 && c.results[0].kind === "agent")
                c.execute(c.results[0])
                t.check("tst_cmd_agent_runs_orca", cmds.indexOf("orca new claude fix the failing test") !== -1 && c.query === "", cmds.join(" | "))
                c.query = "24-hour"
                t.check("tst_cmd_setting_found", c.results.length >= 1 && c.results[0].kind === "setting", JSON.stringify(c.results.map(r => r.label)))
                c.execute(c.results[0])
                t.check("tst_cmd_setting_opens_menu", bus.indexOf("menu:open:bar") !== -1, bus.join(","))
                c.query = "lock"
                c.execute(c.results[0])
                t.check("tst_cmd_power_lock", cmds.indexOf("loginctl lock-session") !== -1)
                c.query = "shot ask why is this red"
                c.execute(c.results[0])
                t.check("tst_cmd_shot_ask", cmds.some(x => x.indexOf("grim") !== -1 && x.indexOf("why is this red") !== -1))
                c.query = "> tok"
                c.query = "/notes"
            } else if (step === 8) {
                t.check("tst_cmd_files", c.results.length === 1 && c.results[0].label === "notes.md", JSON.stringify(c.results))
                c.query = "> tok"
                t.check("tst_cmd_clip_search", c.results.length === 1 && c.results[0].id === "3", JSON.stringify(c.results))
                c.execute(c.results[0])
                t.check("tst_cmd_clip_copies", cmds.some(x => x.indexOf("decode") !== -1 && x.endsWith(" 3")))
                tick.running = false
                t.done()
            }
        }
    }
}
