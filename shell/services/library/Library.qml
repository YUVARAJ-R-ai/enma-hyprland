pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "library.js" as L

// YouTube search and the owner's videos, for the player in the dock. Nothing is looked up until it is asked for;
// a search sends only the typed words to YouTube.
Singleton {
    id: root

    readonly property var opts: (Settings.module("music") || { options: {} }).options
    readonly property var folders: Array.isArray(opts.folders) ? opts.folders : []
    property bool dryRun: false
    property var videos: []
    property var answers: []
    property string asked: ""            // the words the answers belong to
    property string trouble: ""
    readonly property bool searching: finder.running
    readonly property bool scanning: scanner.running
    signal ran(var cmd)

    function run(cmd) { ran(cmd); if (!dryRun) Quickshell.execDetached(cmd) }
    function search(words) {
        const q = String(words || "").trim()
        if (!q || (q === asked && (answers.length || finder.running))) return
        asked = q
        answers = []
        trouble = ""
        if (finder.running) { finder.words = ""; finder.running = false }   // it starts again, with the new words, once it has stopped
        else find()
    }
    function find() {
        finder.words = asked
        finder.command = [Paths.ytdlp, "--ignore-config", "--no-update", "--no-warnings", "--flat-playlist", "--dump-json", "--", "ytsearch15:" + asked]
        ran(finder.command)
        if (!dryRun) finder.running = true
    }
    function scan() {
        if (scanner.running || !folders.length || dryRun) return
        scanner.command = [Paths.python, Paths.services + "/library/videos.py"].concat(folders)
        scanner.running = true
    }
    function play(item) {
        if (item.kind === "youtube") run([Paths.chrome, "--app=https://www.youtube.com/watch?v=" + item.id])
        else if (item.kind === "video") run(["mpv", "--save-position-on-quit", "--force-window"].concat(Paths.mpris ? ["--script=" + Paths.mpris] : [], ["--", item.path]))
        else if (item.url) run(L.from(item.app) === "spotify" ? ["spotify", item.url] : ["mpv", "--force-window", "--", item.url])
    }

    Process {
        id: finder
        property string words: ""
        stdout: StdioCollector { onStreamFinished: if (finder.words === root.asked && text.trim()) root.answers = L.answers(text) }
        onExited: code => { if (words !== root.asked) root.find(); else if (code !== 0 && !root.answers.length) root.trouble = "YouTube did not answer. Check the connection, or open YouTube itself." }
    }
    Process { id: scanner; stdout: StdioCollector { onStreamFinished: root.videos = L.videos(text) } }
}
