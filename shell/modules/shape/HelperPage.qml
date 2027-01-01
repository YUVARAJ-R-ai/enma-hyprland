pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.copilot
import "../../services/copilot/copilot.js" as C
import "icons.js" as I

// Ask the model on this computer: commands, errors, small code, git. The dock's own field is where you type.
Item {
    id: page
    required property var menu           // the MenuView: naming its type here would be a circle
    readonly property bool shown: menu.active && visible
    readonly property var parts: C.blocks(Copilot.answer)
    readonly property var kind: C.kind(Copilot.kind)
    onShownChanged: if (shown) Copilot.look()
    Component.onCompleted: if (shown) Copilot.look()

    Row {
        id: kinds
        spacing: 8
        Repeater {
            model: C.KINDS
            Btn { required property var modelData; height: 38; size: 15; text: modelData.label; main: Copilot.kind === modelData.id; onClicked: Copilot.choose(modelData.id) }
        }
    }
    Row {
        anchors.right: parent.right
        height: 38
        spacing: 8
        Words {
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 14; opacity: .7
            text: Copilot.busy ? (Copilot.answer ? "Writing…" : Copilot.ready ? "Thinking…" : "Waking up…") : Copilot.awake ? "Awake, on this computer only" : "Asleep, on this computer only"
        }
        Btn { visible: Copilot.busy; height: 38; size: 15; text: "Stop"; onClicked: Copilot.stop() }
        Btn { visible: !Copilot.busy && Copilot.asked !== ""; height: 38; size: 15; text: "New"; onClicked: Copilot.forget() }
    }

    Rectangle {   // what goes along with the question
        id: along
        readonly property bool git: Copilot.kind === "git"
        visible: git || Copilot.selected !== ""
        y: 48; width: parent.width; height: 36
        radius: Math.min(10, Theme.radius)
        color: Qt.alpha(Theme.paper, .065)
        Words {
            anchors { left: parent.left; leftMargin: 14; right: alongBtn.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: 14
            opacity: along.git || Copilot.withSelected ? 1 : .6
            text: along.git ? (Copilot.folder ? "In " + Copilot.folder.replace(Paths.home, "~") : "No open terminal, so no folder to look at") : (Copilot.withSelected ? "With the selected text: " : "Selected text, not included: ") + Copilot.selected.slice(0, 200).replace(/\s+/g, " ")
        }
        Btn {
            id: alongBtn
            visible: !along.git || Copilot.folders.length > 1
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            quiet: true; size: 14
            text: along.git ? "Other folder" : Copilot.withSelected ? "Leave out" : "Include"
            onClicked: along.git ? Copilot.nextFolder() : Copilot.withSelected = !Copilot.withSelected
        }
    }

    Column {   // nothing asked yet
        visible: Copilot.asked === "" && !Copilot.trouble
        y: along.visible ? 104 : 60; width: parent.width
        spacing: 10
        Words { text: "For example"; font.pixelSize: 15; opacity: .7 }
        Repeater { model: page.kind.tries; Btn { required property string modelData; text: modelData; maxWidth: page.width; onClicked: page.menu.fill(modelData) } }
    }

    Flickable {
        id: flick
        y: along.visible ? 96 : 50
        width: parent.width; height: parent.height - y
        visible: Copilot.asked !== "" || Copilot.trouble !== ""
        contentHeight: body.implicitHeight + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            width: parent.width - 8
            spacing: 10
            Words { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: Copilot.asked; font.pixelSize: 18; heavy: 650 }
            Repeater {
                model: page.parts.length       // a number, so a part is kept while its text grows
                Item {
                    id: part
                    required property int index
                    readonly property var block: page.parts[index] || { code: false, lang: "", text: "" }
                    readonly property bool shell: C.isShell(block)
                    readonly property bool written: !Copilot.busy || index < page.parts.length - 1
                    width: body.width
                    implicitHeight: block.code ? box.height : words.implicitHeight
                    height: implicitHeight
                    TextEdit {
                        id: words
                        visible: !part.block.code
                        width: parent.width
                        readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText
                        activeFocusOnPress: false
                        text: part.block.code ? "" : part.block.text
                        font { family: Theme.fontRead; pixelSize: 16; variableAxes: ({ wght: 500 }) }
                        color: Theme.paper; selectionColor: Theme.hot; selectedTextColor: Theme.hotFg
                    }
                    Rectangle {
                        id: box
                        visible: part.block.code
                        width: parent.width
                        height: visible ? code.implicitHeight + 24 + (part.written ? 46 : 0) : 0
                        radius: Math.min(12, Theme.radius)
                        color: Qt.alpha(Theme.abyss, .55)
                        border { width: 1; color: Qt.alpha(Theme.paper, .16) }
                        TextEdit {
                            id: code
                            x: 16; y: 12; width: parent.width - 32
                            readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere; textFormat: TextEdit.PlainText
                            activeFocusOnPress: false
                            text: part.block.code ? part.block.text : ""
                            font { family: Theme.fontData; pixelSize: 15 }
                            color: Theme.paper; selectionColor: Theme.hot; selectedTextColor: Theme.hotFg
                        }
                        Row {
                            visible: part.written
                            anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 10 }
                            spacing: 8
                            Btn { property bool done: false; height: 34; size: 14; main: !part.shell; text: done ? "Copied" : "Copy"; onClicked: { Copilot.copy(part.block.text); done = true; again.restart() } Timer { id: again; interval: 1500; onTriggered: parent.done = false } }
                            Btn { visible: part.shell; height: 34; size: 14; main: true; text: "Put in terminal"; onClicked: { Copilot.type(part.block.text); page.menu.dismiss() } }
                            Words { visible: part.shell && C.risky(part.block.text); anchors.verticalCenter: parent.verticalCenter; text: "This can change or delete things. Read it first."; font.pixelSize: 14; color: Theme.amber }
                        }
                    }
                }
            }
            Words { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; color: Theme.amber; text: Copilot.trouble || (Copilot.cut ? "It ran out of room here. Ask it to go on." : "") }
            Words { visible: !Copilot.busy && Copilot.answer !== ""; width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 13; opacity: .6; text: "A small model wrote this and it can be wrong. Type again to follow up." }
        }
    }
}
