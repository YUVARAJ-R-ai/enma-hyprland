import QtQuick
import QtTest
import "../core/js/settings.js" as S
import "../core/js/nixexport.js" as N

TestCase {
    name: "nixexport"

    readonly property var sample: ({
        safeMode: false,
        modules: {
            bar: { enabled: true, variant: "banners",
                   options: { clock24h: false, kanji: ["学", "作"], label: 'say "hi" \\ ${x}' } },
            "my-mod": { enabled: false, variant: "v", options: {} }
        }
    })

    function test_to_nix_roundtrip_shape() {
        const n = N.toNix(sample)
        verify(n.indexOf("programs.osRise.settings = {") === 0, n)
        verify(n.indexOf('bar.variant = "banners";') !== -1, n)
        verify(n.indexOf('bar.options.kanji = [ "学" "作" ];') !== -1, n)
        verify(n.indexOf('label = "say \\"hi\\" \\\\ \\${x}";') !== -1, n)
        verify(n.indexOf('modules."my-mod".enabled = false;') !== -1, n)
        verify(n.trim().endsWith("};"), n)
    }

    function test_to_nix_sorted() {
        const n = N.toNix(sample)
        verify(n.indexOf("modules.bar.") < n.indexOf('modules."my-mod".'))
    }

    function test_to_nix_drops_errors() {
        const n = N.toNix(Object.assign({ errors: ["x"] }, sample))
        verify(n.indexOf("errors") === -1, n)
    }

    function test_atomic_save_payload() {
        const text = S.serialize(sample)
        const back = JSON.parse(text)
        compare(back.version, 1)
        compare(back.modules.bar.options.kanji, ["学", "作"])
        compare(back.modules["my-mod"].enabled, false)
        verify(text.indexOf('"version": 1') !== -1)
    }
}
