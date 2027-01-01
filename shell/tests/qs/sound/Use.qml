import QtQuick
import qs.services.audio

// Loaded only once the private sound system runs.
Item {
    readonly property var audio: Audio
}
