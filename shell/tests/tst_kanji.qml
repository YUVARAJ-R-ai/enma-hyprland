import QtQuick
import QtTest
import "../services/kanji/kanji.js" as K

TestCase {
    name: "kanji"

    function test_kanji_basic() {
        compare(K.glyph(1, K.DEFAULT), "学")
        compare(K.glyph(2, K.DEFAULT), "作")
        compare(K.glyph(5, K.DEFAULT), "鍛")
    }

    function test_kanji_fallback() {
        compare(K.glyph(6, K.DEFAULT), "6")
        compare(K.glyph(-98, K.DEFAULT), "-98")
        compare(K.glyph(1, []), "1")
        compare(K.glyph(2, ["学", ""]), "2")
        compare(K.glyph(1, null), "学")
    }

    function test_slots_fixed_plus_extra() {
        compare(K.slots(5, [2, 7, -98]), [1, 2, 3, 4, 5, 7])
    }

    function test_slots_empty() {
        compare(K.slots(0, []), [])
        compare(K.slots(3, [3, 1]), [1, 2, 3])
    }
}
