import QtQuick
import QtTest
import "../services/focus/focus.js" as F

TestCase {
    name: "focus"
    readonly property var rules: F.DEFAULT_RULES
    function test_classify() {
        compare(F.classify({ cls: "kitty", title: "nvim" }, rules), "focus")
        compare(F.classify({ cls: "firefox", title: "Funny cats - YouTube — Mozilla Firefox" }, rules), "drift")
        compare(F.classify({ cls: "firefox", title: "NixOS manual" }, rules), "neutral")
        compare(F.driftLabel({ cls: "firefox", title: "x - YouTube" }, rules), "YouTube")
        compare(F.classify({ cls: "", title: "" }, rules), "neutral")
    }
}
