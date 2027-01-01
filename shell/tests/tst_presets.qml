import QtQuick
import QtTest
import "../modules/menu/presets.js" as P

TestCase {
    name: "presets"
    readonly property var builtin: ({ Minimal: { modules: { bar: { variant: "summon" }, stamp: { enabled: false } } } })
    function test_apply_merges_over_user() {
        const user = { version: 1, modules: { bar: { options: { clock24h: true } }, stamp: { enabled: true } }, presets: { Mine: { modules: {} } } }
        const out = P.apply(user, builtin.Minimal)
        compare(out.modules.bar.variant, "summon")
        compare(out.modules.bar.options.clock24h, true)      // untouched user choice survives
        compare(out.modules.stamp.enabled, false)
        compare(out.presets.Mine, { modules: {} })           // saved presets survive
        compare(user.modules.bar.variant, undefined)          // input not mutated
        compare(P.apply(null, builtin.Minimal).modules.bar.variant, "summon")
    }
    function test_capture_and_list() {
        const user = { modules: { bar: { variant: "rails" } } }
        const saved = P.capture(user, "Mine")
        compare(saved.presets.Mine, { modules: { bar: { variant: "rails" } } })
        compare(P.names(builtin, saved), ["Minimal", "Mine"])
        compare(P.find(builtin, saved, "Mine"), { modules: { bar: { variant: "rails" } } })
        compare(P.find(builtin, saved, "Nope"), null)
        compare(P.capture(user, "  ").presets, undefined)    // no empty names
    }
}
