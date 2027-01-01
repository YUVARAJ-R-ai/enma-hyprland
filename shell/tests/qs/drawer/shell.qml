import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/cmdline"

// The app drawer: every control reaches its panel, power asks twice, launches are counted and announced, pin and hide work.
ShellRoot {
    QsTest { id: t }
    property var cmds: []
    property var bus: []
    property int closed: 0
    Connections { target: Bus; function onRequest(target, action, arg) { bus.push(target + ":" + action + ":" + arg) } }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1200
        DrawerContent { id: c; anchors.fill: parent; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")); onDone: closed++ }
    }
    function app(n) { return { label: n, sub: "", keywords: [], kind: "app", id: n.toLowerCase(), icon: "" } }
    function control(id) { return c.lists.controls.find(x => x.id === id) }
    Timer {
        interval: 600; running: true
        onTriggered: {
            c.apps = Array.from({ length: 95 }, (_, i) => app("App" + (100 + i)))
            c.opened()
            t.check("pages", c.pages > 1 && c.perPage >= c.cols * 3, c.pages + "x" + c.perPage)
            c.lists.controls.filter(x => x.kind === "control").forEach(x => {
                const before = closed
                c.execute(x)
                t.check("control_" + x.id, bus[bus.length - 1] === x.bus[0] + ":" + x.bus[1] + ":" + (x.bus[2] || "null") && closed === before + 1, bus[bus.length - 1])
            })
            c.execute(control("poweroff"))
            t.check("power_asks_first", cmds.length === 0 && c.confirm === "poweroff", cmds.join())
            c.opened()
            t.check("reopening_forgets_the_question", c.confirm === "")
            c.execute(control("poweroff")); c.execute(control("poweroff"))
            t.check("power_second_press", cmds.indexOf("systemctl poweroff") >= 0, cmds.join())
            c.query = "app107"
            c.execute(c.rows[0])
            t.check("launch_announced", bus[bus.length - 1] === "shape:opening:App107", bus[bus.length - 1])
            t.check("launch_counted", c.habits.counts.app107 === 1 && c.used.length === 1 && c.used[0].id === "app107")
            c.save({ counts: c.habits.counts, pinned: ["app150"], hidden: ["app100"] })
            t.check("pinned_comes_first", c.used[0].id === "app150")
            t.check("hidden_leaves_the_grid", !c.shownApps.some(a => a.id === "app100"))
            c.query = "app100"
            t.check("hidden_is_still_found", c.rows[0].id === "app100")
            c.query = ""
            c.step("down"); t.check("arrows_start", c.sel !== null)
            c.point(5, 5, 3); t.check("still_mouse_picks_nothing", c.selected === 0)
            c.point(6, 5, 3); t.check("moved_mouse_picks", c.selected === 3)
            t.done()
        }
    }
}
