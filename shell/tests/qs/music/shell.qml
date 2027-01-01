import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./modules/music"
import "./services/media"

// The stage offscreen (no D-Bus, so no player): cava runs only while playing, moves the scene, and everything rests after.
ShellRoot {
    QsTest { id: t }
    MusicContent { id: m; width: 1280; height: 800 }
    Stage { id: s; width: 640; height: 400 }
    property int step: 0
    property real at: 0
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 5) {
                t.check("tst_music_quiet_without_player", !Media.present && !m.cavaWanted && !s.heard && s.now === 0)
                t.check("tst_music_scene_of_world", s.place.scene === "strokes" && s.ready, s.place.scene)
                s.playing = true
            } else if (step === 25) {
                t.check("tst_music_hears_cava", s.heard && s.bars.length === 32, s.bars.length)
                t.check("tst_music_beats", s.beats.length > 0, s.beats.length)
                s.playing = false
            } else if (step === 40) {
                t.check("tst_music_stops_listening", !s.heard && !s.listening)
                at = s.now
            } else if (step === 45) {
                t.check("tst_music_comes_to_rest", s.now === at && Math.max(...s.bars) < 0.02, s.now - at)
                s.empty = true
                t.check("tst_music_empty_stage_is_clean", s.beats.length === 0)
                tick.running = false
                t.done()
            }
        }
    }
}
