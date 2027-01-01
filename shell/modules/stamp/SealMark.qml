pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.hypr
import "../../services/kanji/kanji.js" as K

// Seal Stamp (spec 5.7): on a workspace switch its kanji stamps in the centre like a hanko seal,
// holds, then fades. One-shot; idle at opacity 0 so the window can unmap.
Item {
    id: mark

    readonly property string moduleId: "stamp"
    property string glyph: ""
    readonly property bool active: anim.running
    // The desktop signs of the bar module (read as settings data, not code).
    readonly property var kanji: {
        const b = Settings.module("bar")
        return b && Array.isArray(b.options.kanji) ? b.options.kanji : K.DEFAULT
    }

    opacity: 0

    function play(id) {
        if (!(id > 0)) return   // special workspaces (scratchpad) have negative ids: no seal
        glyph = K.glyph(id, kanji)
        anim.restart()
    }

    Connections {
        target: Hypr
        function onWorkspaceSwitched(id) { if ((Settings.module(mark.moduleId) || { options: {} }).options.show === true) mark.play(id) }
    }

    Item {
        id: seal
        anchors.centerIn: parent
        width: 150
        height: 150
        rotation: -4   // hand-stamped, slightly off square

        Plate { anchors.fill: parent; k: 0.8; color: Theme.hot }
        Plate { anchors { fill: parent; margins: 7 } k: 0.6; color: "transparent"; border.color: Qt.alpha(Theme.hotFg, 0.7); border.width: 2 }
        Text {
            anchors.centerIn: parent
            text: mark.glyph
            font.family: Theme.fontKanji
            font.pixelSize: mark.glyph.length > 1 ? 64 : 104
            color: Theme.hotFg
        }
    }

    SequentialAnimation {
        id: anim
        ParallelAnimation {
            NumberAnimation { target: mark; property: "opacity"; from: 0; to: 1; duration: Theme.motion.stamp / 4 }
            NumberAnimation {
                target: seal; property: "scale"; from: 1.8; to: 1
                duration: Theme.motion.stamp / 4
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.ease.snap
            }
        }
        PauseAnimation { duration: Theme.motion.stamp / 4 }
        NumberAnimation { target: mark; property: "opacity"; to: 0; duration: Theme.motion.stamp / 2 }
    }
}
