import QtQuick
import QtTest
import "../modules/motion/curves.js" as C

TestCase {
    name: "curves"

    readonly property var table: ({
        snap: { bezier: ["snap,0.2,1.25,0.3,1"], animation: ["windows,1,2.5,snap,popin 88%", "borderangle,0"] },
        glide: { bezier: ["wind,0.05,0.9,0.1,1.05"], animation: ["windows,1,6,wind,slide", "borderangle,0"] }
    })

    function test_snap_commands() {
        const c = C.commands(table, "snap")
        compare(c[0], "bezier snap,0.2,1.25,0.3,1")
        verify(c.indexOf("animation windows,1,2.5,snap,popin 88%") !== -1)
    }

    function test_unknown_variant() {
        compare(C.commands(table, "x"), C.commands(table, "snap"))
    }

    function test_no_loop_anywhere() {
        Object.keys(table).forEach(v => C.commands(table, v).forEach(c => verify(c.indexOf("loop") === -1, c)))
    }

    function test_batch_string() {
        compare(C.batch(table, "glide"), "keyword bezier wind,0.05,0.9,0.1,1.05 ; keyword animation windows,1,6,wind,slide ; keyword animation borderangle,0")
    }

    function test_bad_table() {
        compare(C.commands(null, "snap"), [])
        compare(C.batch({}, "snap"), "")
    }

    function test_wishes() {
        const w = C.wishes({ gaps: 400, between: "x ; dispatch exit", border: 3, corners: "round", shadow: false, dim: 20, speed: "off" })
        verify(w.indexOf("general:gaps_out 60") >= 0 && w.indexOf("general:gaps_in 5") >= 0 && w.indexOf("decoration:rounding 20") >= 0, w.join("|"))
        verify(w.indexOf("decoration:shadow:enabled false") >= 0 && w.indexOf("decoration:dim_strength 0.2") >= 0 && w.indexOf("animations:enabled false") >= 0)
        verify(!C.wishes({ corners: "world" }).some(c => c.indexOf("rounding") >= 0))
    }
    function test_pace() {
        compare(C.paced(C.commands(table, "snap"), "calm")[1], "animation windows,1,3.8,snap,popin 88%")
        compare(C.paced(C.commands(table, "snap"), "world"), C.commands(table, "snap"))
        compare(C.paced(["animation borderangle,0"], "quick"), ["animation borderangle,0"])
    }
    function test_look() {
        const l = C.look({ general: { gaps_in: 5 }, decoration: { shadow: { range: 26 } } }, { winAccent: "#E9bd6c", accent: "#7d1712" }, 10)
        compare(l, ["general:gaps_in 5", "decoration:shadow:range 26", "decoration:rounding 10",
                    "general:col.active_border rgb(e9bd6c) rgb(7d1712) 45deg", "general:col.inactive_border rgba(e9bd6c40)"])
        verify(C.batch(table, "snap", l).endsWith(" ; keyword general:col.inactive_border rgba(e9bd6c40)"))
    }

    function test_look_takes_only_colours_and_numbers() {
        const l = C.look({}, { winAccent: "#fff ; dispatch exit", accent: undefined }, "9 ; dispatch exit").join("|")
        verify(l.indexOf("dispatch") === -1, l)
    }
}
