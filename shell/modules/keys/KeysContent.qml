pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.keys
import "../../services/keys/keys.js" as K

// Names, ages and who may use each key; never a value. The form sits outside the list: a new look at Zepher rebuilds the
// list and would take half a typed key with it.
Item {
    id: root

    readonly property string moduleId: "keys"
    readonly property var groups: K.groups(KeyStore.keys)
    readonly property var st: KeyStore.state
    readonly property bool fresh: KeyStore.failed === null
    readonly property bool canWrite: fresh && st.write === true && !KeyStore.busy
    readonly property bool canEdit: fresh && st.edit === true && !KeyStore.busy
    property string picked: ""           // the opened key
    property string sure: ""             // the key whose Remove was pressed once
    property string form: ""             // "", "add" or "replace"
    property string formName: ""
    property string place: ""            // a project's id, "" is everywhere
    property alias nameField: nameLine.input   // tests
    property alias valueField: valueLine.input

    implicitHeight: body.implicitHeight + 48

    function reset() { picked = ""; sure = ""; closeForm() }
    function closeForm() { form = ""; valueLine.input.text = ""; nameLine.input.text = "" }
    function openAdd() { closeForm(); picked = ""; place = ""; form = "add"; nameLine.input.forceActiveFocus() }
    function openReplace(name, projectId) { closeForm(); formName = name; place = projectId || ""; form = "replace"; valueLine.input.forceActiveFocus() }
    function save(verb) {
        const name = form === "add" ? nameLine.input.text.trim() : formName
        if (!canWrite || !valueLine.input.text || !K.NAME.test(name)) return
        KeyStore.run(verb, name, place ? "project" : "global", place, valueLine.input.text)
    }
    Connections { target: KeyStore; function onChanged(verb) { if (verb === "add" || verb === "replace") root.closeForm(); if (verb === "remove") root.picked = "" } }

    component Note: Label { width: parent ? parent.width : 0; wrapMode: Text.Wrap; font.pixelSize: 15; color: Theme.muted }
    component Command: Note { font.family: "JetBrains Mono"; font.pixelSize: 14; color: Theme.paper }
    component Line: Plate {
        id: line
        property alias input: input
        property string hint: ""
        signal accepted()
        width: body.width
        height: 40
        border { width: 1; color: input.activeFocus ? Theme.you : Qt.alpha(Theme.paper, 0.14) }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            font { family: Theme.fontRead; pixelSize: 16; variableAxes: ({ "wght": 500 }) }
            color: Theme.paper; selectionColor: Theme.hot; selectedTextColor: Theme.hotFg
            Accessible.name: line.hint
            onAccepted: line.accepted()
            Label { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; text: line.hint; color: Theme.muted }
        }
    }

    Frame { anchors.fill: parent }

    Flickable {
        anchors { fill: parent; leftMargin: 26; rightMargin: 26; topMargin: 22; bottomMargin: 20 }
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            width: parent.width
            spacing: 12

            PanelTitle { width: parent.width; glyph: "鍵"; text: "Keys" }

            Column {   // Zepher could not be asked
                visible: !root.fresh
                width: parent.width
                spacing: 8
                Label { text: "Keys unavailable."; weight: 600 }
                Note { text: KeyStore.failed ? KeyStore.failed.text : "" }
                Chip { visible: KeyStore.failed !== null && KeyStore.failed.retry; text: "Try again"; onClicked: KeyStore.refresh() }
            }

            Column {   // what the state needs
                visible: root.fresh && root.st.text !== ""
                width: parent.width
                spacing: 8
                Note { text: root.st.text; color: root.st.setup ? Theme.paper : Theme.amber }
                Command { visible: text !== ""; text: root.st.command || "" }
                Chip { visible: root.st.setup === true; text: KeyStore.busy ? "Setting up…" : "Set up keys"; active: true; onClicked: KeyStore.run("setup", "") }
            }

            Repeater {   // stores that could not be read; the good keys still show below
                model: root.fresh ? K.problems(KeyStore.keys, KeyStore.status) : []
                Note { required property string modelData; text: modelData; color: Theme.amber }
            }

            Column {
                visible: KeyStore.keys !== null && root.st.setup !== true
                width: parent.width
                spacing: 12
                opacity: root.fresh ? 1 : 0.45
                Repeater {
                    model: root.groups
                    Column {
                        id: group
                        required property var modelData
                        width: body.width
                        spacing: 4
                        visible: modelData.keys.length > 0 || modelData.id === ""
                        Label { title: true; text: group.modelData.name; font.pixelSize: 15 }
                        Note { visible: text !== ""; text: group.modelData.note; font.pixelSize: 13; elide: Text.ElideMiddle; wrapMode: Text.NoWrap }
                        Note { visible: group.modelData.keys.length === 0; text: "No keys here yet." }
                        Repeater {
                            model: group.modelData.keys
                            Column {
                                id: key
                                required property var modelData
                                readonly property string uid: K.id(modelData)
                                readonly property bool opened: root.picked === uid && root.canEdit
                                width: body.width
                                spacing: 8
                                Item {
                                    width: parent.width
                                    height: 46
                                    Plate { anchors.fill: parent; visible: over.containsMouse || key.opened }
                                    Label { x: 10; y: 3; width: parent.width - 20; elide: Text.ElideRight; text: key.modelData.name }
                                    Label { x: 10; y: 24; width: parent.width - 20; elide: Text.ElideRight; font.pixelSize: 14; color: Theme.muted; text: [K.age(key.modelData.ageDays), K.who(key.modelData.agents)].filter(t => t).join(", ") }
                                    MouseArea {
                                        id: over
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: root.canEdit
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.sure = ""; root.picked = key.opened ? "" : key.uid }
                                        Accessible.role: Accessible.Button
                                        Accessible.name: "Change " + key.modelData.name
                                    }
                                }
                                Flow {
                                    visible: key.opened
                                    width: parent.width
                                    spacing: 6
                                    Label { height: 34; verticalAlignment: Text.AlignVCenter; text: "Who may use it "; color: Theme.muted }
                                    Chip { text: "Only you"; active: !K.words(key.modelData.agents).length; onClicked: key.allow("none") }
                                    Repeater {
                                        model: key.opened ? K.known(key.modelData.agents) : []
                                        Chip {
                                            required property string modelData
                                            text: modelData
                                            accent: Theme.agent
                                            active: K.words(key.modelData.agents).indexOf(modelData) >= 0
                                            onClicked: key.allow(modelData)
                                        }
                                    }
                                    Chip { text: "Every agent"; accent: Theme.agent; active: K.words(key.modelData.agents).indexOf("all") >= 0; onClicked: key.allow("all") }
                                }
                                Row {
                                    visible: key.opened
                                    spacing: 6
                                    Chip { visible: root.canWrite; text: "New value"; onClicked: root.openReplace(key.modelData.name, key.modelData.projectId) }
                                    Chip {
                                        text: root.sure === key.uid ? "Remove for good?" : "Remove"
                                        active: root.sure === key.uid
                                        onClicked: {
                                            if (root.sure !== key.uid) { root.sure = key.uid; return }
                                            root.sure = ""
                                            KeyStore.run("remove", key.modelData.name, key.modelData.scope, key.modelData.projectId)
                                        }
                                    }
                                }
                                function allow(name) { KeyStore.run("allow", modelData.name, modelData.scope, modelData.projectId, "", K.switched(modelData.agents, name)) }
                            }
                        }
                    }
                }
            }

            Note { visible: KeyStore.note !== ""; text: KeyStore.note; color: Theme.amber }

            Column {
                visible: root.form !== "" && root.fresh && root.st.write === true
                width: parent.width
                spacing: 8
                Rectangle { width: parent.width; height: 1; color: Theme.line }
                Label { title: true; font.pixelSize: 15; text: root.form === "replace" ? "New value for " + root.formName : "New key" }
                Line { id: nameLine; visible: root.form === "add"; hint: "Name, like OPENAI_API_KEY"; onAccepted: valueLine.input.forceActiveFocus() }
                Note { visible: root.form === "add" && nameLine.input.text.trim() !== "" && !K.NAME.test(nameLine.input.text.trim()); text: "Only letters, numbers and _, and no number first."; color: Theme.amber }
                Line { id: valueLine; hint: "Value"; input.echoMode: TextInput.Password; input.passwordCharacter: "•"; onAccepted: root.save(root.form) }
                Flow {
                    visible: root.form === "add"
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: root.form === "add" ? root.groups : []
                        Chip { required property var modelData; text: modelData.name; active: root.place === modelData.id; onClicked: root.place = modelData.id }
                    }
                }
                Note { visible: root.form === "add"; text: "A project that isn't here yet gets its first key in its own folder: zepher key add NAME" }
                Row {
                    spacing: 6
                    Chip { text: KeyStore.busy ? "Saving…" : "Save"; active: true; onClicked: root.save(root.form) }
                    Chip { visible: root.form === "add" && KeyStore.noteCode === "already_exists"; text: "Replace the old value"; onClicked: root.save("replace") }
                    Chip { text: "Cancel"; onClicked: root.closeForm() }
                }
            }
            Chip { visible: root.canWrite && root.form === ""; text: "Add a key"; onClicked: root.openAdd() }

            Column {
                visible: root.fresh && rep.count > 0
                width: parent.width
                spacing: 8
                Rectangle { width: parent.width; height: 1; color: Theme.line }
                Repeater {
                    id: rep
                    model: root.fresh ? K.warnings(KeyStore.status) : []
                    Column {
                        id: warn
                        required property var modelData
                        width: body.width
                        spacing: 2
                        Note { text: warn.modelData.text; color: Theme.amber }
                        Command { visible: text !== ""; text: warn.modelData.command }
                    }
                }
            }
        }
    }
}
