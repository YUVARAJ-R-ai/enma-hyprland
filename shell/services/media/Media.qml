pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../core"
import "../library/library.js" as L

// What is playing, from any player Linux can see (MPRIS). Event-driven; `position` is read on demand.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property string chosen: ""          // dbusName picked by the owner; "" = whatever is playing
    readonly property var player: players.find(p => p.dbusName === chosen) || players.find(p => p.isPlaying) || players[0] || null
    readonly property bool present: player !== null
    readonly property bool playing: present && player.isPlaying
    readonly property string title: present ? player.trackTitle || player.identity || "" : ""
    readonly property string artist: present ? player.trackArtist || "" : ""
    readonly property string art: present ? player.trackArtUrl || "" : ""
    readonly property string app: present ? player.identity || "" : ""
    readonly property real length: present && player.lengthSupported ? player.length : 0

    function position() { return present && player.positionSupported ? player.position : 0 }   // seconds, now
    function progress() { return length > 0 ? Math.max(0, Math.min(1, position() / length)) : 0 }
    function toggle() { if (present && player.canTogglePlaying) player.togglePlaying() }
    readonly property bool canShuffle: present && player.shuffleSupported && player.canControl
    readonly property bool shuffled: canShuffle && player.shuffle
    function shuffle() { if (canShuffle) player.shuffle = !player.shuffle }
    readonly property bool canRepeat: present && player.loopSupported && player.canControl
    readonly property int repeats: !canRepeat ? 0 : player.loopState === MprisLoopState.Track ? 2 : player.loopState === MprisLoopState.Playlist ? 1 : 0   // 0 no, 1 all, 2 this one
    function repeat() { if (canRepeat) player.loopState = [MprisLoopState.Playlist, MprisLoopState.Track, MprisLoopState.None][repeats] }
    function next() { if (present && player.canGoNext) player.next() }
    function previous() { if (present && player.canGoPrevious) player.previous() }
    function seek(fraction) { if (present && player.canSeek && length > 0) player.position = Math.max(0, Math.min(1, fraction)) * length }

    readonly property bool canSeek: present && player.canSeek && length > 0
    readonly property bool canVolume: present && player.volumeSupported && player.canControl
    readonly property real volume: canVolume ? player.volume : 0
    function setVolume(v) { if (canVolume) player.volume = Math.max(0, Math.min(1, v)) }
    function seekBy(seconds) { if (canSeek) player.position = Math.max(0, Math.min(length - 1, position() + seconds)) }

    // What was played, newest first (Settings: Music). Private windows count too, as players do not say so.
    property var recent: []
    function forget() { recent = []; history.setText("[]") }
    FileView {
        id: history; path: Paths.state + "/recent-songs.json"; atomicWrites: true; printErrors: false
        onLoaded: try { const l = JSON.parse(text()); if (Array.isArray(l)) root.recent = l } catch (e) { /* torn file: starts again */ }
    }

    // The last song, so an empty stage still has something to say. Written a moment after the song changes.
    property var last: ({ title: "", artist: "", art: "", app: "" })
    readonly property string song: playing ? JSON.stringify({ title: title, artist: artist, art: art, app: app }) : ""
    onSongChanged: if (song !== "") settle.restart()
    Timer {
        id: settle; interval: 1500
        onTriggered: {
            if (root.song === "" || root.song === JSON.stringify(root.last)) return
            root.last = JSON.parse(root.song)
            if (((Settings.module("music") || { options: {} }).options).history !== false) {
                root.recent = L.remember(root.recent, Object.assign({ url: String((root.player.metadata || {})["xesam:url"] || "") }, root.last), 40)
                history.setText(JSON.stringify(root.recent))
            }
            writer.command = ["sh", "-c", 'mkdir -p "${1%/*}" && printf "%s" "$2" > "$1"', "sh", lastFile.path, root.song]
            writer.running = true
        }
    }
    Process { id: writer }
    FileView {
        id: lastFile; path: Paths.state + "/last-song.json"; printErrors: false
        onLoaded: try { root.last = Object.assign({}, root.last, JSON.parse(text())) } catch (e) { /* torn file: no last song */ }
    }
}
