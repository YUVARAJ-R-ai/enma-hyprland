import QtQuick
import QtTest
import "../modules/wartable/war.js" as W

TestCase {
    name: "war"
    function test_territories() {
        const ws = [
            { id: 2, windows: [{ cls: "kitty", title: "nvim" }] },
            { id: -98, windows: [{ cls: "x", title: "scratch" }] },
            { id: 1, windows: [{ cls: "Orca", title: "orca" }, { cls: "firefox", title: "docs" }] },
            { id: 4, windows: [] }
        ]
        const t = W.territories(ws, { working: 1 })
        compare(t.map(x => x.id), [1, 2, 4])          // special workspaces aren't territories
        verify(t[0].agent)                             // Orca there and an agent working
        verify(!t[1].agent)
        compare(t[0].windows.length, 2)
        verify(!W.territories(ws, { working: 0 })[0].agent)
        verify(W.territories([{ id: 3, windows: [{ cls: "os-rise-agent-screen", title: "" }] }], { working: 0 })[0].agent)
        verify(W.territories([{ id: 5, windows: [{ cls: "cage", title: "" }] }], { working: 0 })[0].agent)   // tools/agent-screen
    }
    function test_layout_grid() {
        compare(W.grid(5), { cols: 3, rows: 2 })
        compare(W.grid(1), { cols: 1, rows: 1 })
        compare(W.grid(0), { cols: 1, rows: 1 })
    }
}
