import QtQuick
import qs.core

// Reports what the core singletons look like from inside a loaded module, and uses a sibling type
// the way every real module does (Abort.qml uses AbortContent.qml).
QtObject {
    objectName: "good-instance"
    readonly property var registry: Registry
    readonly property var settings: Settings
    readonly property var part: GoodPart {}
}
