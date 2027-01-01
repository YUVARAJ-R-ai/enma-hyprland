import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/cockpit"

ShellRoot {
    QsTest { id: t }
    CockpitContent { id: c; width: 1440; height: 900 }
    property int dones: 0
    Connections { target: c; function onDone() { dones++ } }
    Timer {
        interval: 700; running: true
        onTriggered: {
            t.check("tst_cockpit_hidden_costs_nothing", !c.active && c.rd === 0)
            t.check("tst_cockpit_agents", c.info.cards.length === 2 && c.info.cards.every(x => x.handle), JSON.stringify(c.info.cards))
            t.check("tst_cockpit_data", c.info.time !== "" && c.info.say !== "" && c.info.hour.kanji.length === 1, JSON.stringify(c.info.say))
            c.shown = true
            t.check("tst_cockpit_reads_when_shown", c.info.memory.f > 0, c.info.memory.short)
            up.start()
        }
    }
    Timer {
        id: up; interval: 900
        onTriggered: {
            t.check("tst_cockpit_drawn", c.rd === 1 && c.active)
            c.shown = false
            down.start()
        }
    }
    Timer { id: down; interval: 500; onTriggered: { t.check("tst_cockpit_gone", !c.active); t.done() } }
}
