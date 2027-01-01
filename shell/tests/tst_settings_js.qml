import QtQuick
import QtTest
import "../core/js/settings.js" as S

TestCase {
    name: "settings"

    readonly property var bar: ({
        id: "bar", kind: "surface", preload: true,
        variants: { banners: "Banners.qml", rails: "Rails.qml" }, default: "banners",
        options: {
            clock24h: { type: "bool", default: false },
            size: { type: "enum", default: "m", choices: ["s", "m", "l"] },
            kanji: { type: "list", default: ["学", "作"] }
        }
    })
    readonly property var menu: ({ id: "menu", kind: "surface", preload: true,
        variants: { panel: "Panel.qml" }, default: "panel", options: {} })
    readonly property var stamp: ({ id: "stamp", kind: "surface", preload: true,
        variants: { seal: "Seal.qml" }, default: "seal", options: {} })
    readonly property var all: [bar, menu, stamp]

    function test_reset() {
        const u = { version: 1, modules: { world: { options: { current: "loki", corners: "round" } }, bar: { variant: "rails" } } }
        verify(S.changed(u, "world", ["current"])); verify(S.changed(u, "bar")); verify(!S.changed(u, "osd")); verify(!S.changed(u, "world", ["current", "corners"]))
        const w = S.reset(u, "world", ["current"])
        compare(w.modules.world, { options: { current: "loki" } }); compare(w.modules.bar, { variant: "rails" })
        compare(S.reset(u, "bar").modules.bar, undefined); compare(u.modules.bar.variant, "rails")   // the input is left alone
    }
    function test_resolve_defaults() {
        const r = S.resolve(all, {}, null)
        compare(r.errors.length, 0)
        compare(r.safeMode, false)
        compare(r.modules.bar.enabled, true)
        compare(r.modules.bar.variant, "banners")
        compare(r.modules.bar.options.clock24h, false)
        compare(r.modules.bar.options.kanji, ["学", "作"])
        compare(r.modules.stamp.variant, "seal")
    }

    function test_resolve_nix_over_manifest() {
        const r = S.resolve(all, { modules: { bar: { options: { clock24h: true } } } }, null)
        compare(r.modules.bar.options.clock24h, true)
    }

    function test_resolve_user_over_nix() {
        const r = S.resolve(all, { modules: { bar: { options: { clock24h: true } } } },
                            { modules: { bar: { options: { clock24h: false } } } })
        compare(r.modules.bar.options.clock24h, false)
    }

    function test_resolve_unknown_module() {
        const r = S.resolve(all, {}, { modules: { zzz: { enabled: true } } })
        verify(!("zzz" in r.modules))
        compare(r.errors.length, 1)
        verify(r.errors[0].indexOf("zzz") !== -1)
    }

    function test_resolve_bad_type() {
        const r = S.resolve(all, {}, { modules: { bar: { options: { clock24h: "yes" } } } })
        compare(r.modules.bar.options.clock24h, false)
        compare(r.errors.length, 1)
    }

    function test_resolve_unknown_option() {
        const r = S.resolve(all, {}, { modules: { bar: { options: { ghost: 1 } } } })
        verify(!("ghost" in r.modules.bar.options))
        compare(r.errors.length, 1)
    }

    function test_resolve_bad_variant() {
        const r = S.resolve(all, {}, { modules: { bar: { variant: "nope" } } })
        compare(r.modules.bar.variant, "banners")
        compare(r.errors.length, 1)
    }

    function test_resolve_good_variant() {
        const r = S.resolve(all, {}, { modules: { bar: { variant: "rails" } } })
        compare(r.modules.bar.variant, "rails")
    }

    function test_resolve_bad_enum() {
        const r = S.resolve(all, {}, { modules: { bar: { options: { size: "xxl" } } } })
        compare(r.modules.bar.options.size, "m")
        compare(r.errors.length, 1)
    }

    function test_resolve_bad_enabled() {
        const r = S.resolve(all, {}, { modules: { bar: { enabled: "no" } } })
        compare(r.modules.bar.enabled, true)
        compare(r.errors.length, 1)
    }

    function test_resolve_non_object_user() {
        const r = S.resolve(all, {}, [1, 2])
        compare(r.modules.bar.enabled, true)
        compare(r.errors.length, 1)
    }

    function test_resolve_safe_mode() {
        const r = S.resolve(all, {}, { safeMode: true })
        compare(r.safeMode, true)
        compare(r.modules.bar.enabled, true)
        compare(r.modules.menu.enabled, true)
        compare(r.modules.stamp.enabled, false)
    }

    function test_defaults_not_shared() {
        const r = S.resolve(all, {}, null)
        r.modules.bar.options.kanji.push("x")
        compare(bar.options.kanji.default.length, 2)
    }

    function test_validate_manifest() {
        compare(S.validateManifest(bar), [])
        verify(S.validateManifest({ id: "x" }).length > 0)
        verify(S.validateManifest(Object.assign({}, bar, { default: "nope" })).length > 0)
    }

    function test_set_option_immutable() {
        const before = { modules: { bar: { options: { clock24h: false } } } }
        const snapshot = JSON.stringify(before)
        const after = S.setOption(before, "bar", "clock24h", true)
        compare(JSON.stringify(before), snapshot)
        compare(after.modules.bar.options.clock24h, true)
    }

    function test_set_option_module_fields() {
        const after = S.setOption({}, "bar", "variant", "rails")
        compare(after.modules.bar.variant, "rails")
        const off = S.setOption(after, "stamp", "enabled", false)
        compare(off.modules.stamp.enabled, false)
        compare(off.modules.bar.variant, "rails")
    }
}
