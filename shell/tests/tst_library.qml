import QtQuick
import QtTest
import "../services/library/library.js" as L

TestCase {
    name: "Library"
    function test_time() { compare(L.time(3725), "1:02:05"); compare(L.time(65.9), "1:05"); compare(L.time(-3), "0:00") }
    function test_answers() {
        const a = L.answers('{"id":"mPZkdNFkNps","title":"Rain","channel":"Calm","duration":65}\nnoise\n{"id":"--proxy=evil","title":"x"}\n{"id":"aaaaaaaaaaa","title":"Now"}')
        compare(a.map(v => v.title + "|" + v.sub), ["Rain|Calm, 1:05", "Now|Live"])
    }
    function test_videos() {
        compare(L.videos('[{"path":"/v/a.mkv","name":"a","folder":"v","at":90},{"path":"/v/b.mkv","name":"b","folder":"v","at":0}]').map(v => v.sub), ["Continue at 1:30, v", "v"])
        compare(L.videos("oops"), [])
    }
    function test_remember() {
        const a = { title: "A", artist: "x" }, b = { title: "B", artist: "x" }
        compare(L.remember([a, b], b, 5).map(s => s.title), ["B", "A"])
        compare(L.remember([a], b, 1).length, 1); compare(L.remember([a], { title: "" }, 5).length, 1)
        compare(L.from("Google Chrome"), "youtube"); compare(L.from("Spotify"), "spotify"); compare(L.from("mpv"), "file")
    }
}
