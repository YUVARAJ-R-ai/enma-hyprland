import QtQuick
import QtTest
import "../modules/shape/shape.js" as S
import "../modules/shape/suit.js" as P

TestCase {
    name: "Shape"

    function test_status_order() {
        const s = { needs: 1, battery: { pct: 9, discharging: true }, quest: "Read", song: "Rain", date: "Thu" }
        compare(S.status(s).text, "1 waiting")
        s.needs = 0; compare(S.status(s).text, "Battery 9%")
        s.battery.discharging = false; s.timer = { text: "Focus 9m", waiting: false }; compare(S.status(s).kind, "timer")
        s.timer.waiting = true; compare(S.status(s).text, "Read")
        s.quest = ""; compare(S.status(s).kind, "music")
        s.song = ""; compare(S.status(s).kind, "timer")
        s.timer.text = ""; compare(S.status(s).text, "Thu")
    }
    function test_search() {
        const items = [{ label: "Loki", kind: "world" }, { label: "Google Chrome", also: ["browser"], kind: "app" }, { label: "Inbox", also: ["chrome"], kind: "window" }, { label: "Chromium", kind: "app" }]
        compare(S.search(items, "chrom", 8).map(i => i.label), ["Chromium", "Inbox", "Google Chrome"])
        compare(S.search(items, "browser", 8)[0].label, "Google Chrome")
        compare(S.search(items, "", 8).map(i => i.kind), ["world", "window"])
        compare(S.search(items, "zzz", 8).length, 0)
    }
    function test_desks() {
        compare(S.desks([3, 1, -98], 1).map(d => d.id + (d.on ? "*" : "")), ["1*", "3"])
        compare(S.desks([1], 4).map(d => d.id), [1, 4])       // an empty desktop you are on counts
    }
    function test_covered() {
        const at = { x: 870, y: 1143, width: 180, height: 57 }
        const w = (x, y, wd, h, more) => Object.assign({ at: [x, y], size: [wd, h], workspace: { id: 1, name: "1" }, mapped: true }, more)
        verify(!S.covered([], 1, "", at))
        verify(S.covered([w(8, 8, 1904, 1184)], 1, "", at))                                        // tiled
        verify(!S.covered([w(8, 8, 1904, 1184)], 2, "", at))                                       // on another workspace
        verify(!S.covered([w(100, 100, 600, 400)], 1, "", at))                                     // floating, elsewhere
        verify(S.covered([w(700, 700, 600, 480)], 1, "", at))                                      // floating, over it
        verify(!S.covered([w(8, 8, 1904, 1130)], 1, "", at))                                       // space reserved
        verify(!S.covered([w(8, 8, 1904, 1184, { hidden: true }), {}, null], 1, "", at))
        verify(S.covered([w(8, 8, 1904, 1184, { workspace: { id: -98, name: "special:notes" } })], 1, "special:notes", at))
    }
    function test_day_starts_at_five() {
        compare(S.day(new Date(2026, 11, 25, 4, 59)), "2026-12-24")
        compare(S.day(new Date(2026, 11, 25, 5, 0)), "2026-12-25")
        compare(S.day(new Date(2027, 0, 1, 1, 0)), "2026-12-31")
    }
    function test_today() {
        const qs = [{ id: "a", title: "A" }, { id: "b", title: "B" }]
        compare(S.today(null, qs, "d2").offer, true)
        compare(S.today({ day: "d1", id: "b", title: "B", state: "later" }, qs, "d2"), { quest: { id: "a", title: "A" }, offer: true })
        compare(S.today({ day: "d2", id: "b", title: "B", state: "started" }, qs, "d2"), { quest: { id: "b", title: "B" }, offer: false })
        compare(S.today({ day: "d2", id: "b", title: "B", state: "done" }, qs, "d2").quest, null)
        compare(S.today({ day: "d2", id: "b", title: "B", state: "started" }, null, "d2").quest.title, "B")   // offline
        compare(S.today({ day: "d2", id: "b", title: "B", state: "started" }, [], "d2").quest, null)          // finished elsewhere
        compare(S.today(null, null, "d2").quest, null)
    }
    function test_plates() {
        for (const k in P.KITS) for (const h of [236, 300, 420, 520, 720]) {
            const q = P.KITS[k].build(h, h > 500 ? 184 : 0).map(p => P.ready(p, 200, h > 500 ? 184 : 0))
            q.forEach(p => {
                verify(p.count >= 3 && p.count <= 24, k + " outline of " + p.count)
                verify(p.d + p.t <= P.KITS[k].total, k + " piece ends late: " + (p.d + p.t))
                compare(P.pose(p, P.KITS[k].total), Qt.matrix4x4())
                compare(P.alpha(p, 0), p.keep ? 1 : 0)
            })
        }
    }
    function test_month() {
        const now = new Date(2026, 11, 29), m = S.month(new Date(2026, 11, 1), now, true)       // 1 December 2026 is a Tuesday
        compare(m.length, 42); compare(m[0].day, 30); verify(!m[0].inside); compare(m[1].day, 1); verify(m[1].inside)
        compare(m.filter(d => d.today).map(d => d.day), [29])
        compare(S.month(new Date(2026, 11, 1), now, false)[2].day, 1); compare(S.weekdays(false)[0], "Su"); compare(S.weekdays(true)[6], "Su")
        compare(S.month(new Date(2027, 1, 1), now, true)[0].day, 1)                             // starts on the first cell
    }
    function test_pages() {
        compare(S.pages({}).map(p => p.id), ["home", "media", "desktops", "computer", "helper"])
        compare(S.pages({ media: false, home: false }).map(p => p.id), ["home", "desktops", "computer", "helper"])
    }
    function test_windows() {
        const w = (at, size, id) => ({ address: "0xab", title: "", ipc: { at: at, size: size, workspace: { id: id }, class: "kitty" } })
        const l = S.windows([w([960, 0], [960, 1200], 2), w([1800, 0], [960, 600], 1), w([0, 0], [9, 9], -98), { address: "1", ipc: {} }], 1920, 1200)
        compare(l.length, 2); compare([l[0].desk, l[0].x, l[0].w, l[0].h, l[0].address, l[0].title], [2, .5, .5, 1, "ab", "Window"])
        compare(l[1].x + l[1].w, 1)                                                             // stays inside its desktop
    }
    function test_wide_plates_keep_the_middle() {
        compare(P.out(300, 184), 300); compare(P.out(528, 184), 528)          // under the words of the small shape
        compare(P.out(38, 184), -146); compare(P.out(682, 184), 866)
    }
    function test_mirror() {
        const m = P.mirror({ p: [[100, 1], [200, 2]], o: [230, 5], f: "translateX(-64px) rotateY(12deg) scale(.4)" })
        compare(m.p, [[520, 2], [620, 1]])
        compare(m.f, "translateX(64px) rotateY(-12deg) scale(.4)")
    }
}
