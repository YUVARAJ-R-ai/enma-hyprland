import QtQuick
import QtTest
import "../modules/warm/warm.js" as W

TestCase {
    name: "warm"
    readonly property string plenty: "MemTotal:       15757824 kB\nMemFree:          800000 kB\nMemAvailable:    6000000 kB\n"
    readonly property string little: "MemTotal:       15757824 kB\nMemAvailable:    3000000 kB\n"

    function test_chosen_only() {
        compare(W.commands({ files: true, chrome: false }, plenty), [["thunar", "--daemon"]])
        compare(W.commands({ files: true, chrome: true }, plenty).length, 2)
        compare(W.commands({ files: false, chrome: false }, plenty), [])
    }
    function test_never_when_memory_is_short() {
        compare(W.commands({ files: true, chrome: true }, little), [])
        compare(W.commands({ files: true, chrome: true }, ""), [])
    }
}
