import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/wartable"

ShellRoot {
    id: root
    property var cmds: []
    QsTest { id: t }
    property int picked: 0
    WarContent {
        id: w; width: 1280; height: 800
        workspaces: [{ id: 1, windows: [{ cls: "kitty", title: "nvim", handle: null, address: "abc" }] }, { id: 3, windows: [] }, { id: -98, windows: [] }]
        dryRun: true
        onSent: c => root.cmds.push(c)
        onChosen: id => picked = id
    }
    property int step: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 1) { w.play() }
            else if (step === 8) {
                t.check("tst_war_territories", w.lands.length === 2 && w.dims.cols === 2, JSON.stringify(w.lands))
                t.check("tst_war_entered", w.opacity === 1)
                // drag the window from desktop 1 to where desktop 3 is drawn, then drop one back on its own desktop
                const win = w.tiles[0].windows[0]
                let x = 0, y = 0
                for (let gx = 0; gx < 1280 && !x; gx += 20) for (let gy = 0; gy < 800; gy += 20) if (w.deskAt(gx, gy) === 3) { x = gx; y = gy; break }
                w.carry(win, 1, x, y); w.drop()
                t.check("tst_war_drag_moves", x > 0 && root.cmds.length === 1 && root.cmds[0] === "movetoworkspacesilent 3,address:0xabc", JSON.stringify(root.cmds))
                w.carry(win, 3, x, y); w.drop()
                w.carry(win, 1, 2, 2); w.drop()
                t.check("tst_war_drop_beside_does_nothing", root.cmds.length === 1 && w.carried === null)
                w.choose(3)
                t.check("tst_war_choose", picked === 3)
                tick.running = false
                t.done()
            }
        }
    }
}
