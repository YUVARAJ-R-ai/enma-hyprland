import QtQuick
import QtTest
import "../services/storage/storage.js" as S

TestCase {
    function test_a_scan_that_stopped_halfway_says_so() {
        const half = { scannedAt: 5, done: false, categories: [{ id: "cache", items: [] }] }
        const b = S.ended(half)
        verify(b.done); compare(b.categories.map(c => c.id), ["cache", "stopped"]); verify(b.categories[1].error)
        verify(S.ended(null).categories[0].error)
        const whole = { done: true, categories: [] }
        compare(S.ended(whole), whole)
    }
    name: "storage"
    function test_df() {
        const d = S.df("Mounted on 1B-blocks Used Avail\n/home 1000 890 110\n/mnt/drive1 2000 500 1500\n")
        compare(d.length, 2); compare(d[0].mount, "/home"); fuzzyCompare(d[0].pct, 0.89, 0.0001)
    }
    function test_level() { compare([0.5, 0.85, 0.9, 0.95].map(p => S.level(p)).join(","), "ok,warn,warn,crit") }
    function test_warns_once_per_level() {
        const w = (told, pct) => { const r = S.warning(told, pct, 0.85, 0.95); return (r.tell ? "tell " : "quiet ") + r.told }
        compare(w("ok", 0.9), "tell warn"); compare(w("warn", 0.91), "quiet warn"); compare(w("warn", 0.96), "tell crit")
        compare(w("crit", 0.9), "quiet crit"); compare(w("warn", 0.84), "quiet warn")   // hovering at the line stays quiet
        compare(w("warn", 0.7), "quiet ok"); compare(w("ok", 0.5), "quiet ok")
    }
    function test_look_into_folders() {
        const trees = { "/d": { folder: "/d", at: 5, total: 100, rows: [["/d/a", 60, true], ["/d/a/b", 50, true], ["/d/a/b/c", 40, true], ["/d/f", 30, false]] } }
        const top = S.look(trees, "/d")
        compare(top.rows.map(r => r.name + r.bytes).join(), "a60,f30"); compare(top.rest, 10)
        compare(S.look(trees, "/d/a").rows.map(r => r.name).join(), "b"); compare(S.look(trees, "/d/a").rest, 10)
        compare(S.look(trees, "/d/a/b/c"), null)       // deeper than was measured
        compare(S.look(trees, "/dx"), null); compare(S.look({}, "/d"), null)
        compare(S.look({ "/": { folder: "/", at: 1, total: 9, rows: [["/home", 8, true]] } }, "/").rows[0].name, "home")
    }
    function test_cleared_rows_go_at_once() {
        const b = { done: true, categories: [{ id: "cache", bytes: 60, all: { bytes: 50, action: "cache-all" },
            items: [{ action: "cache:a", bytes: 30, note: "" }, { action: "cache:b", bytes: 20, note: "" }, { action: "cache:c", bytes: 10, note: "in use now" }] }] }
        const one = S.cleared(b, "cache:a").categories[0], all = S.cleared(b, "cache-all").categories[0]
        compare(one.items.length, 2); compare(one.bytes, 30); compare(one.all.bytes, 20)
        compare(all.items.map(i => i.action).join(), "cache:c"); compare(all.bytes, 10); compare(all.all, null)
        compare(S.cleared(b, "trash-empty").categories[0], b.categories[0]); compare(S.cleared(null, "x"), null)
    }
    function test_human() { compare(S.human(0), "0 B"); compare(S.human(1536), "1.5 KB"); compare(S.human(64e9), "59.6 GB") }
    function test_procs_grouped_orca_as_one() {
        const ps = [
            "1 0 100 systemd", "500 1 50000 Hyprland", "600 500 300000 firefox", "601 600 200000 Isolated Web Co",
            "700 500 100000 orca", "701 700 400000 claude", "702 701 50000 node", "800 500 20000 kitty", "801 800 9000 zsh"
        ].join("\n")
        const g = S.procs(ps)
        compare(g.map(x => x.app + ":" + x.rss + ":" + x.count), ["Orca:550000:3", "firefox:500000:2", "Hyprland:50000:1", "kitty:29000:2", "systemd:100:1"])
        const tops = [{ address: "a", pid: 600 }, { address: "b", pid: 800 }, { address: "c", pid: 0 }]
        compare(g.map(x => S.windows(x, tops).join()), ["", "a", "", "b", ""])
    }
}
