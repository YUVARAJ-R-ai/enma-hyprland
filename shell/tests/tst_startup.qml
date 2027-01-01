import QtQuick
import QtTest

// The startup screen (nix/boot/sddm) with a pretend SDDM: a finger and a password, and a typed password never gets lost.
Item {
    id: scene
    width: 1280; height: 800
    // what SDDM gives a theme
    property var config: ({ finger: "true", pictures: "/nowhere" })
    property var sessionModel: ListModel { property int lastIndex: 0; ListElement { name: "Hyprland" } }
    property var userModel: ListModel { property string lastUser: "sam" }
    property var keyboard: ({ capsLock: false })
    property var sddm: QtObject {
        property var calls: []
        property bool canSuspend: true; property bool canReboot: true; property bool canPowerOff: true
        signal loginFailed(); signal loginSucceeded(); signal informationMessage(string message)
        function login(user, password, session) { calls.push(password) }
    }
    Loader { id: page; anchors.fill: parent }

    TestCase {
        name: "startup screen"
        when: windowShown
        readonly property var it: page.item
        function init() { scene.sddm.calls = []; page.source = ""; page.source = Qt.resolvedUrl("../../nix/boot/sddm/Main.qml"); verify(it) }
        function write(t) { for (const c of t) keyClick(c) }
        function test_a_password_goes_straight_in() {
            write("abc"); keyClick(Qt.Key_Return)
            compare(scene.sddm.calls, ["abc"]); compare(it.touching, false)
            scene.sddm.loginFailed(); verify(it.failed); compare(it.message, "Wrong password. Try again.")
            write("x"); keyClick(Qt.Key_Return); compare(scene.sddm.calls, ["abc", "x"])
        }
        function test_enter_alone_starts_the_sensor() {
            keyClick(Qt.Key_Return); keyClick(Qt.Key_Return)
            compare(scene.sddm.calls, [""]); verify(it.touching)
            scene.sddm.informationMessage("Place your right index finger on the fingerprint reader"); verify(it.touching)
            scene.sddm.informationMessage("Failed to match fingerprint"); scene.sddm.loginFailed(); scene.sddm.loginFailed()
            verify(it.message.startsWith("Finger not recognised"), it.message)
            tryCompare(it, "touching", false, 2000)
            keyClick(Qt.Key_Return); compare(scene.sddm.calls, ["", ""])
        }
        function test_a_password_typed_while_it_waits() {
            keyClick(Qt.Key_Return); write("abc"); keyClick(Qt.Key_Return)
            compare(scene.sddm.calls, [""])           // SDDM would ignore it now
            scene.sddm.loginFailed(); scene.sddm.loginFailed()
            tryVerify(() => scene.sddm.calls.length === 2, 2000); compare(scene.sddm.calls[1], "abc")
        }
        function test_no_answer_from_the_sensor() {
            it.patience = 300
            keyClick(Qt.Key_Return); write("abc"); keyClick(Qt.Key_Return)
            tryVerify(() => scene.sddm.calls.length === 2, 2000); compare(scene.sddm.calls[1], "abc")
        }
        function test_five_wrong_fingers_are_enough() {
            it.patience = 300
            for (let i = 1; i <= 5; i++) {
                keyClick(Qt.Key_Return); compare(scene.sddm.calls.length, i)
                scene.sddm.informationMessage("Failed to match fingerprint"); scene.sddm.loginFailed(); scene.sddm.loginFailed()
                compare(it.misses, i); tryCompare(it, "touching", false, 2000)
            }
            verify(!it.finger); verify(it.message.startsWith("Too many"), it.message)
            write("abc"); keyClick(Qt.Key_Return); compare(scene.sddm.calls[5], "abc")
        }
        function test_no_finger_saved() {
            keyClick(Qt.Key_Return); scene.sddm.informationMessage("Authentication service cannot retrieve authentication info"); scene.sddm.loginFailed()
            verify(it.message.indexOf("Type your password") >= 0, it.message)
        }
        function test_without_a_sensor() {
            scene.config = { pictures: "/nowhere" }; init()
            verify(!it.finger); keyClick(Qt.Key_Return); compare(scene.sddm.calls, [""]); compare(it.touching, false)
            scene.config = { finger: "true", pictures: "/nowhere" }
        }
    }
}
