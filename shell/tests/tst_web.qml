import QtQuick
import QtTest
import "../services/web/web.js" as W

TestCase {
    name: "Web"
    function test_places() {
        compare(W.read("").places, [])
        compare(W.read(" rain ").places.map(p => p.id + p.q), ["googlerain", "youtuberain", "spotifyrain", "helperrain"])
        compare(W.read("yt lo-fi beats").places.map(p => p.id + " " + p.q), ["youtube lo-fi beats"])
        verify(W.read("SP daft punk").only)
        verify(!W.read("google chrome").only); verify(!W.read("yt").only); verify(!W.read("g ").only)
    }
    function test_commands_keep_the_words_whole() {
        compare(W.command("youtube", "a&b #1", "chrome"), ["chrome", "--app=https://www.youtube.com/results?search_query=a%26b%20%231"])
        compare(W.command("spotify", "AC/DC", "chrome"), ["spotify", "spotify:search:AC%2FDC"])
        compare(W.command("google", "--help", "chrome"), ["chrome", "https://www.google.com/search?q=--help"])
        compare(W.command("spotify", "", "chrome"), ["spotify"])
    }
    function test_goes_to_the_window_that_is_open() {
        const w = [{ address: "1", cls: "google-chrome" }, { address: "2", cls: "chrome-www.youtube.com__-Default" }, { address: "3" }]
        compare(W.open("youtube", w).address, "2")
        compare(W.open("spotify", w), null); compare(W.open("lens", w), null)
    }
}
