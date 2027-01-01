pragma ComponentBehavior: Bound
import QtQuick

// Login screen (SDDM, Qt 6). Only plain QtQuick here, so the password line works whatever happens to the picture,
// which loads on its own from Painting.qml (the lock screen's file). If this file cannot load, SDDM shows its own form.
Rectangle {
    id: root
    width: 1920
    height: 1200
    color: "#000000"

    readonly property real u: Math.max(0.8, height / 950)
    readonly property color paper: "#e9e1cf"
    readonly property color blood: "#c8321f"
    readonly property color alarm: "#e18f80"
    readonly property string face: garamond.status === FontLoader.Ready ? garamond.name : Qt.application.font.family
    readonly property string pictures: "file://" + (config.pictures || "/var/lib/os-rise/lock")
    property int session: Math.max(0, sessionModel.lastIndex)
    property string message: ""
    property bool failed: false
    property date now: new Date()

    // The field is never disabled: a check that gives no answer must not lock anyone out.
    // Enter with nothing typed asks for the finger. SDDM checks one thing at a time and silently drops a second one, so a
    // password typed while the sensor waits is held, and goes in when the sensor is done or stays silent for too long.
    property int misses: 0               // after 5 wrong fingers only the password counts, until the next start
    readonly property bool finger: config.finger === "true" && misses < 5
    property bool touching: false
    property string held: ""
    property bool counted: false         // SDDM reports one wrong finger twice
    property string heard: ""            // what the sensor last said
    property int patience: 14000         // the sensor itself stops after 10 seconds (nix/parts/fingerprint-lock.nix)
    function login(word) {
        if (touching) { if (word) { held = word; message = "The sensor stops in a moment, then your password goes in." } return }
        failed = false
        heard = ""
        counted = false
        touching = finger && !word
        message = touching ? "Touch the sensor." : "Checking…"
        waiting.interval = patience
        waiting.restart()
        sddm.login(user.text, word, session)
    }
    Timer {
        id: waiting
        onTriggered: {
            const word = root.held
            if (!root.touching) { if (root.message === "Checking…") root.message = "No answer yet. Press Enter again." }
            else { root.touching = false; root.held = ""; if (word) root.login(word); else if (!root.failed) root.message = "" }
        }
    }
    function fingerFailed() {
        waiting.interval = 700           // SDDM says "failed" a little before it is free again
        waiting.restart()
        if (!counted && /failed|match/i.test(heard)) { counted = true; misses++ }
        if (held) return
        failed = true
        message = /timed? ?out/i.test(heard) ? "The sensor stopped waiting. Press Enter to use it again, or type your password."
            : misses >= 5 ? "Too many wrong fingers. Type your password." : /finger/i.test(heard) ? "Finger not recognised. Press Enter to try again, or type your password." : "The sensor can't be used, or no finger is saved. Type your password."
        shake.restart()
    }

    Connections {
        target: sddm
        function onLoginFailed() { if (root.touching) { root.fingerFailed(); return } waiting.stop(); root.failed = true; root.message = "Wrong password. Try again."; password.text = ""; password.forceActiveFocus(); shake.restart(); if (art.item) (art.item as Item)["repaint"](0.62) }
        function onLoginSucceeded() { root.message = "" }
        function onInformationMessage(message) { if (root.touching) { if (/finger|time/i.test(message)) root.heard = message; return } root.failed = false; root.message = message }
    }
    Timer { interval: 60000 - Date.now() % 60000; running: true; repeat: true; onTriggered: { root.now = new Date(); interval = 60000 } }
    FontLoader { id: garamond; source: root.pictures + "/garamond.ttf" }

    Loader {
        id: art
        anchors.fill: parent
        source: "Painting.qml"
        asynchronous: true
        onLoaded: {
            item.brush = root.paper
            item.markInk = root.blood
            item.mark = "門"
            item.picture = root.pictures + "/john.jpg"
            item.order = root.pictures + "/john-order.png"
        }
    }

    component Words: Text {
        font { family: root.face; pixelSize: 18 * root.u; variableAxes: ({ wght: 500 }) }
        color: root.paper
    }
    component Choice: Words {   // a word that can be clicked, or reached with Tab and pressed with Enter or Space
        id: choice
        signal chosen()
        activeFocusOnTab: true
        font.underline: activeFocus
        opacity: activeFocus || mouse.containsMouse ? 1 : 0.7
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onReturnPressed: chosen()
        Keys.onEnterPressed: chosen()
        Keys.onSpacePressed: chosen()
        MouseArea { id: mouse; anchors { fill: parent; margins: -10 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: choice.chosen() }
    }
    component Line: TextInput {
        width: parent ? parent.width : 0
        height: 48 * root.u
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        font { family: root.face; pixelSize: 24 * root.u; variableAxes: ({ wght: 500 }) }
        color: "#fff6e8"
        activeFocusOnTab: true
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: parent.activeFocus ? root.blood : "#5c1a10" }
    }

    Column {
        x: root.width * 0.6
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(root.width * 0.34, 420 * root.u)
        transform: Translate { id: jolt }
        Words { text: Qt.formatDateTime(root.now, "HH:mm"); font.pixelSize: 96 * root.u; font.letterSpacing: -2 }
        Words { text: Qt.formatDateTime(root.now, "dddd d MMMM"); font.pixelSize: 20 * root.u; opacity: 0.78 }
        Item { width: 1; height: 26 * root.u }
        Line { id: user; text: userModel.lastUser; Accessible.name: "User name"; onAccepted: password.forceActiveFocus(); KeyNavigation.tab: password }
        Line {
            id: password
            focus: true
            echoMode: TextInput.Password
            passwordCharacter: "•"
            Accessible.name: "Password"
            onAccepted: root.login(text)
            onTextEdited: if (!root.touching) root.message = ""
            KeyNavigation.tab: sessionName
            KeyNavigation.backtab: user
            rightPadding: root.finger ? 52 * root.u : 0
            Words { visible: !password.text; anchors.verticalCenter: parent.verticalCenter; text: "Password"; font.pixelSize: 24 * root.u; opacity: 0.6 }
            Loader {   // in a file of its own: if it can't be drawn, the password line still works
                active: root.finger
                source: "Finger.qml"
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 36 * root.u; height: width
                opacity: root.touching ? 1 : 0.6
                onLoaded: { item.ink = Qt.binding(() => root.touching ? root.alarm : root.paper); item.pressed.connect(() => { root.login(""); password.forceActiveFocus() }) }
            }
        }
        Words {
            width: parent.width; height: 60 * root.u; topPadding: 12; wrapMode: Text.Wrap
            text: ((root.message || (root.finger && !password.text ? "Or press Enter and touch the sensor." : "")) + (keyboard.capsLock ? " Caps Lock is on." : "")).trim()
            color: root.failed ? root.alarm : root.paper
        }
        SequentialAnimation {
            id: shake
            NumberAnimation { target: jolt; property: "x"; to: -12; duration: 75 }
            NumberAnimation { target: jolt; property: "x"; to: 10; duration: 75 }
            NumberAnimation { target: jolt; property: "x"; to: -5; duration: 75 }
            NumberAnimation { target: jolt; property: "x"; to: 0; duration: 75 }
        }
    }

    Repeater {   // nobody logged in here before: the first user of this computer
        model: userModel
        Item {
            required property string name
            required property int index
            Component.onCompleted: if (index === 0 && !user.text) { user.text = name; password.forceActiveFocus() }
        }
    }
    Repeater {   // reads the session names; draws nothing
        id: sessions
        model: sessionModel
        Item { required property string name }
    }
    Row {
        x: root.width * 0.6
        anchors { bottom: parent.bottom; bottomMargin: root.height * 0.07 }
        spacing: 30 * root.u
        Choice {
            id: sessionName
            text: sessions.count > root.session && sessions.itemAt(root.session) ? sessions.itemAt(root.session)["name"] : "Session"
            onChosen: if (sessions.count) root.session = (root.session + 1) % sessions.count
        }
        Choice { text: "Sleep"; visible: sddm.canSuspend; onChosen: sddm.suspend() }
        Choice { text: "Restart"; visible: sddm.canReboot; onChosen: sddm.reboot() }
        Choice { text: "Shut down"; visible: sddm.canPowerOff; onChosen: sddm.powerOff() }
    }

    Component.onCompleted: (user.text ? password : user).forceActiveFocus()
}
