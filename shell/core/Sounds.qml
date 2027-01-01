pragma Singleton
import QtQuick
import Quickshell

// Optional UI sounds (spec 5.5), off by default: a soft draw on summon, a "tink" on dismiss.
// Played with pw-play; a missing player or file is silent, never an error.
Singleton {
    readonly property bool enabled: ((Settings.module("personality") || { options: {} }).options.sounds) === true
    function always(name, volume) { Quickshell.execDetached(["pw-play", "--volume", String(volume), Quickshell.shellDir + "/assets/sounds/" + name + ".wav"]) }
    function play(name) {
        if (enabled) Quickshell.execDetached(["pw-play", "--volume", "0.4", Quickshell.shellDir + "/assets/sounds/" + name + ".wav"])
    }
}
