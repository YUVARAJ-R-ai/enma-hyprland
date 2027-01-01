import QtQuick
import QtTest
import "../modules/menu/model.js" as Model

TestCase {
    name: "menu_model"

    readonly property var manifests: [
        { id: "stamp", kind: "surface", preload: true, variants: { seal: "Seal.qml" }, default: "seal", options: {} },
        { id: "bar", label: "Bar", kind: "surface", preload: true,
          variants: { banners: "Banners.qml", rails: "Rails.qml" }, default: "banners",
          options: {
              clock24h: { type: "bool", default: false, label: "24-hour clock" },
              size: { type: "enum", default: "m", choices: ["s", "m"] },
              theme: { type: "string", default: "x", rebuild: true }
          } }
    ]
    readonly property var resolved: ({ modules: {
        bar: { enabled: true, variant: "rails", options: { clock24h: true, size: "s", theme: "x" } },
        stamp: { enabled: false, variant: "seal", options: {} } } })

    function test_rows_from_manifests() {
        const rows = Model.rows(manifests, resolved, { bar: { state: "ready", error: "" } })
        compare(rows.map(r => r.id), ["bar", "stamp"])
        compare(rows[0].label, "Bar")
        compare(rows[1].label, "stamp")
        compare(rows[0].variant, "rails")
        compare(rows[0].variants, ["banners", "rails"])
        compare(rows[0].enabled, true)
        compare(rows[1].enabled, false)
        compare(rows[0].options.map(o => o.key), ["clock24h", "size", "theme"])
        compare(rows[0].options[0].value, true)
        compare(rows[0].options[0].label, "24-hour clock")
        compare(rows[0].options[1].choices, ["s", "m"])
        compare(rows[0].options[2].rebuild, true)
        compare(rows[0].options[0].rebuild, false)
        compare(rows[0].state, "ready")
    }

    function test_rows_failed_status() {
        const rows = Model.rows(manifests, resolved, undefined)
        compare(rows[0].state, "unknown")
        const failed = Model.rows(manifests, resolved, { stamp: { state: "failed", error: "boom" } })
        compare(failed[1].state, "failed")
        compare(failed[1].error, "boom")
    }

    function test_rows_module_missing_from_resolved() {
        const rows = Model.rows(manifests, { modules: {} }, {})
        compare(rows[0].variant, "banners")
        compare(rows[0].options[0].value, false)
    }

    // Switching the menu off from inside the menu leaves no way back without a terminal.
    function test_menu_row_cannot_disable_itself() {
        const rows = Model.rows(manifests.concat([{ id: "menu", kind: "surface", preload: true, variants: { panel: "Panel.qml" }, default: "panel", options: {} }]), resolved, {})
        compare(rows.find(r => r.id === "menu").canDisable, false)
        compare(rows.find(r => r.id === "bar").canDisable, true)
    }

    function test_pages_and_search() {
        const rows = Model.rows(manifests.concat([{ id: "brandnew", variants: { a: "A.qml" }, default: "a" }]), resolved, {})
        const pages = Model.pages(rows)
        compare(pages.map(p => p.id), ["worlds", "apps", "look", "panels", "sound", "screens", "more"])
        compare(Model.pageOf(pages, "stamp").id, "look")
        compare(Model.pageOf(pages, "brandnew").id, "more")
        compare(Model.pageOf(pages, "gone").id, "worlds")
        const worlds = [{ id: "sekiro", name: "Sekiro" }]
        compare(Model.search(pages, worlds, [], "  "), [])
        compare(Model.search(pages, worlds, [], "sek")[0].world, "sekiro")
        compare(Model.search(pages, worlds, [], "DOCK")[0].target, "panels")   // "Dock and panels" starts with it
        compare(Model.search(pages, worlds, [], "zzz"), [])
    }

    function test_parse_list() {
        compare(Model.parseList("学, 作 ,, 話"), ["学", "作", "話"])
        compare(Model.parseList(""), [])
        compare(Model.formatList(["学", "作"]), "学, 作")
    }

    function test_stepped() {
        compare(Model.stepped({ value: 58, min: 0, max: 60, step: 5 }, 1), 60); compare(Model.stepped({ value: 2, min: 0, step: 5 }, -1), 0); compare(Model.stepped({ value: 2 }, 1), 3)
    }
    function test_parse_int() {
        compare(Model.parseInt("12"), 12)
        compare(Model.parseInt(" -3 "), -3)
        compare(Model.parseInt("1.5"), null)
        compare(Model.parseInt("x"), null)
    }
}
