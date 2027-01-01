import QtQuick
import QtTest
import "../modules/abort/abort.js" as A

TestCase {
    name: "abort"
    function test_first_interrupts_second_kills() {
        let r = A.press(null, 1000)
        compare(r.action, "interrupt")
        r = A.press(r.state, 2500)
        compare(r.action, "kill")
        r = A.press(r.state, 2600)              // after a kill, the next press starts over
        compare(r.action, "interrupt")
    }
    function test_window_expires() {
        let r = A.press(null, 0)
        r = A.press(r.state, 2001)
        compare(r.action, "interrupt")
    }
    function test_targets() {
        const crew = [{ handle: "h1", state: "working" }, { handle: "h2", state: "needs" }, { handle: "h3", state: "finished" }, { handle: "h4", state: "idle" }]
        compare(A.targets(crew), ["h1", "h2"])
    }
}
