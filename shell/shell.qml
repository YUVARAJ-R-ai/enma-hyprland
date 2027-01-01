import QtQuick
import Quickshell
import "./core"

// Root: core IPC plus one isolated ModuleHost per module manifest. Nothing else (rule R3).
ShellRoot {
    // The installed files never change, but Quickshell also sees the folder around them: every program built on this
    // computer restarted the whole cockpit. A new version arrives with the next login instead.
    settings.watchFiles: false
    CoreIpc {}
    Variants {
        model: Registry.manifests.map(m => m.id)
        ModuleHost { required property var modelData; moduleId: modelData }
    }
}
