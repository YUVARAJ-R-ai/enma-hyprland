import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/menu"

// Menu content, isolated: built from real manifests, and every edit applies live through Settings.
ShellRoot {
    QsTest { id: t }
    MenuContent { id: menu; width: 720; height: 560 }
    Timer {
        interval: 300; running: true
        onTriggered: {
            t.check("tst_menu_starts_on_worlds", menu.page.id === "worlds" && menu.section === null)
            t.check("tst_menu_pages", JSON.stringify(menu.pages.map(p => p.id)) === '["worlds","apps","look","panels","sound","screens"]', JSON.stringify(menu.pages.map(p => p.id)))
            menu.step(1); menu.step(1)
            t.check("tst_menu_keys_move_between_pages", menu.page.id === "look")
            menu.query = "24"
            t.check("tst_menu_search_finds_options", menu.hits.length === 1 && menu.hits[0].target === "bar", JSON.stringify(menu.hits))
            menu.open(menu.hits[0])
            t.check("tst_menu_search_opens", menu.section.id === "bar" && menu.query === "" && menu.page.id === "panels")
            menu.savePreset(" Mine ")
            t.check("tst_menu_saved_look_listed", JSON.stringify(menu.presetNames) === '["Mine"]', JSON.stringify(menu.presetNames))
            t.check("tst_menu_rows", JSON.stringify(menu.rows.map(r => r.id)) === '["bar","menu","stamp"]', JSON.stringify(menu.rows.map(r => r.id)))
            menu.picked = "stamp"
            t.check("tst_menu_section_follows_pick", menu.section.id === "stamp")
            menu.setValue("bar", "clock24h", true)
            t.check("tst_menu_option_live", Settings.module("bar").options.clock24h === true)
            menu.setValue("stamp", "enabled", false)
            t.check("tst_menu_disable_live", Settings.module("stamp").enabled === false)
            t.check("tst_menu_keeps_earlier_edit", Settings.module("bar").options.clock24h === true)
            menu.setValue("bar", "kanji", ["学"])
            t.check("tst_menu_list_live", JSON.stringify(Settings.module("bar").options.kanji) === '["学"]')
            const nix = menu.pinText()
            t.check("tst_menu_pin_text", nix.indexOf("programs.osRise.settings = {") === 0 && nix.indexOf("modules.bar.options.clock24h = true;") !== -1, nix)
            t.check("tst_menu_rows_follow_settings", menu.rows[2].enabled === false)
            menu.applyPreset("Mine")
            t.check("tst_menu_saved_look_applies", menu.note.indexOf("Mine") !== -1 && menu.presetNames.length === 1)
            t.done()
        }
    }
}
