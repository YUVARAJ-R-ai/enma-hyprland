pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.orca

// Crew list (spec 6.1): one entry per live Orca agent pane, grouped by project. Working is blue,
// needs-you amber, finished dim. Click focuses the pane in Orca; Orca stays the agent manager.
Item {
    id: root

    readonly property string moduleId: "crew"
    function stateColor(s) { return s === "working" ? Theme.agent : s === "needs" ? Theme.amber : Theme.muted }

    Frame { anchors.fill: parent; accent: Theme.agent }

    implicitHeight: title.height + col.implicitHeight + foot.height + 92

    PanelTitle {
        id: title
        x: 26; y: 22
        width: parent.width - 52
        glyph: "衆"; text: "Agents"; accent: Theme.agent
        note: Orca.counts.working + " working · " + Orca.counts.needs + " need you"
    }

    Flickable {
        anchors { top: title.bottom; topMargin: 18; left: parent.left; leftMargin: 26; right: parent.right; rightMargin: 26; bottom: foot.top; bottomMargin: 8 }
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width
            spacing: 16
            Label { visible: !Orca.available; width: col.width; wrapMode: Text.Wrap; text: "Orca isn't reachable. Start Orca and the crew appears here."; color: Theme.muted }
            Label { visible: Orca.available && !Orca.crew.length; text: "The watch is quiet. No agents running."; color: Theme.muted }
            Repeater {
                model: Orca.groups
                Column {
                    id: grp
                    required property var modelData
                    width: col.width
                    spacing: 4
                    Label { title: true; text: grp.modelData.project; font.pixelSize: 17; weight: 600; color: Theme.paper }
                    Repeater {
                        model: grp.modelData.members
                        Plate {
                            id: m
                            required property var modelData
                            width: grp.width
                            height: 54
                            color: hover.containsMouse ? Qt.alpha(Theme.agent, 0.1) : "transparent"
                            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; rotation: 45; color: root.stateColor(m.modelData.state) }
                            Label { x: 28; y: 6; width: parent.width - (m.modelData.state === "working" ? 150 : 40); elide: Text.ElideRight; text: m.modelData.agent + " · " + m.modelData.title; font.pixelSize: 17; color: Theme.paper }
                            Label { x: 28; y: 29; text: m.modelData.state === "needs" ? "needs you" : m.modelData.state; font.pixelSize: 14; color: root.stateColor(m.modelData.state) }
                            MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Orca.focus(m.modelData.handle) }
                            Chip {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                visible: m.modelData.state === "working"
                                text: "Interrupt"; accent: Theme.agent
                                onClicked: Orca.interrupt(m.modelData.handle)
                            }
                        }
                    }
                }
            }
        }
    }
    Row {
        id: foot
        anchors { left: parent.left; bottom: parent.bottom; margins: 26 }
        spacing: 8
        Chip { text: "Refresh"; accent: Theme.agent; onClicked: Orca.refresh() }
        Chip { text: "Abort all (Super+Esc)"; onClicked: Bus.send("abort", "press") }
    }
}
