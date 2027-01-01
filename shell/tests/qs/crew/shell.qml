import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/orca"
import "./modules/crew"

ShellRoot {
    QsTest { id: t }
    CrewContent { id: c; width: 420; height: 420 }
    Timer {
        interval: 600; running: true
        onTriggered: {
            t.check("tst_crew_groups", Orca.groups.length === 2 && Orca.available, JSON.stringify(Orca.groups))
            t.check("tst_crew_colours", c.stateColor("working") === Theme.agent && c.stateColor("needs") === Theme.amber && c.stateColor("finished") === Theme.muted)
            t.done()
        }
    }
}
