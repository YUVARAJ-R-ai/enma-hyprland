import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services.agents

// Top-centre prompt, mapped only while an agent waits for an answer.
PanelWindow {
    readonly property string moduleId: "agents"
    // The living shape asks when it is on; the keys below work either way.
    readonly property bool shapeAsks: (Registry.status.shape || {}).state === "ready"
    anchors.top: true
    implicitWidth: content.implicitWidth + 72
    implicitHeight: content.implicitHeight + 110
    mask: Region { item: content }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.asking && !shapeAsks
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-approvals"

    ApprovalContent { id: content; x: 36; y: 70 }

    Shortcut { name: "approve"; description: "Allow the agent's request"; onPressed: Agents.approve() }
    Shortcut { name: "deny"; description: "Deny the agent's request"; onPressed: Agents.deny() }
}
