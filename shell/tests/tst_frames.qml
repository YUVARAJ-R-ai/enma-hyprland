import QtQuick
import QtTest
import "../modules/frames/frames.js" as F

TestCase {
    name: "frames"

    function win(o) { return Object.assign({ at: [10, 60], size: [900, 1100], workspace: { id: 1 }, floating: false, fullscreen: 0, mapped: true, hidden: false }, o) }

    function test_opening() {
        compare(F.opening(win({}), [1], 0), { x: 10, y: 60, w: 900, h: 1100 })
        compare(F.opening(win({ size: [180, 600] }), [1], 0), null)
        compare(F.opening(win({ fullscreen: 2 }), [1], 0), null)
        compare(F.opening(win({ workspace: { id: 4 } }), [1], 0), null)
        compare(F.opening(win({}), [1], 3), null)
        compare(F.opening(null, [1], 0), null)
    }

    function test_landing_follows_the_longer_side() {
        const wide = [win({ at: [0, 0], size: [1000, 600] })]
        compare(F.landing(wide, [1], { x: 100, y: 500 }, 10), { x: 0, y: 0, w: 495, h: 600 })
        compare(F.landing(wide, [1], { x: 900, y: 10 }, 10), { x: 505, y: 0, w: 495, h: 600 })
        const tall = [win({ at: [0, 0], size: [500, 1010] })]
        compare(F.landing(tall, [1], { x: 400, y: 900 }, 10), { x: 0, y: 510, w: 500, h: 500 })
    }

    function test_landing_ignores_other_windows() {
        compare(F.landing([win({ floating: true })], [1], { x: 100, y: 100 }, 10), null)
        compare(F.landing([win({ workspace: { id: 2 } })], [1], { x: 100, y: 100 }, 10), null)
        compare(F.landing([win({})], [1], { x: 1500, y: 100 }, 10), null)
        compare(F.landing(null, [1], { x: 0, y: 0 }, 10), null)
    }
}
