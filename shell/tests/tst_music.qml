import QtQuick
import QtTest
import "../modules/music/sound.js" as S

TestCase {
    name: "music"

    function level(v) { const a = []; for (let i = 0; i < S.BARS; i++) a.push(v); return a }

    function test_parse_bars() {
        const b = S.parse("0;500;1000;2000;" + "250;".repeat(28))
        compare(b.length, 32)
        compare(b[1], 0.5)
        compare(b[3], 1)               // never above full
        compare(S.parse("1;2;3"), null)       // half a line while cava starts
        compare(S.parse("x;".repeat(32)), null)
        compare(S.parse(""), null)
    }
    // 120 beats a minute for 6 s at 60 fps: one beat each half second, none from the steady part.
    function test_beats_follow_the_bass() {
        let s = S.start(), beats = 0
        for (let i = 0; i < 360; i++) {
            s = S.step(s, level(i % 30 < 4 ? 0.9 : 0.25), 1 / 60)
            if (s.beat) beats++
        }
        verify(beats >= 11 && beats <= 12, beats)
    }
    function test_silence_and_steady_tone_have_no_beats() {
        let s = S.start(), beats = 0
        for (let i = 0; i < 300; i++) { s = S.step(s, level(0), 1 / 60); if (s.beat) beats++ }
        compare(beats, 0)
        s = S.start()
        for (let i = 0; i < 300; i++) { s = S.step(s, level(0.5), 1 / 60); if (s.beat && i > 30) beats++ }
        compare(beats, 0)
    }
    function test_drop_is_loud_after_quiet_and_rare() {
        let s = S.start(), drops = 0
        for (let i = 0; i < 900; i++) { s = S.step(s, level(i < 400 ? 0.12 : 0.8), 1 / 60); if (s.drop) { drops++; verify(i >= 400) } }
        compare(drops, 1)
    }
    function test_ages() {
        const a = S.ages([10, 9, 7], 11)
        compare(a.length, 8)
        compare(a[0], 1); compare(a[2], 4); compare(a[3], 99)
    }
    function test_seek_shapes() {
        const as = 1.6
        const ring = { kind: "ring", x: 0, y: 0, r: 0.3, from: 0 }
        fuzzyCompare(S.seekAt(ring, 0.3, 0, as), 0.25, 0.001)     // a quarter past the top
        fuzzyCompare(S.seekAt(ring, -0.3, 0, as), 0.75, 0.001)
        verify(S.near(ring, 0.29, 0, as) && !S.near(ring, 0.1, 0, as))
        const candle = { kind: "candle", x: 0.6, y: -0.1, r: 0.3 }
        fuzzyCompare(S.seekAt(candle, 0, 0.05, as), 0.5, 0.001)
        compare(S.seekAt(candle, 0, 0.9, as), 1)
        const line = { kind: "line", x: 0, y: 0.4, r: 0.1 }
        fuzzyCompare(S.seekAt(line, 0, 0, as), 0.5, 0.001)
        compare(S.seekAt(line, -2, 0, as), 0)
        verify(S.near(line, 0.4, 0.41, as) && !S.near(line, 0, 0, as))
    }
    function test_stage_places() {
        const known = S.stage("reactor", "file:///x/tony.jpg", 1.6)
        fuzzyCompare(known.x, (0.187 - 0.5) * 1.6, 0.001)
        // a wider screen crops the picture's top and bottom: the anchor moves with it
        fuzzyCompare(S.stage("reactor", "file:///x/tony.jpg", 2).x, (0.187 - 0.5) * 2, 0.001)
        for (const k of ["reactor", "circle", "snow", "threads", "strings", "sea", "strokes"]) verify(S.stage(k, "", 1.6).r > 0, k)
        compare(S.stage("nonsense", "", 1.6).scene, "strokes")
    }
    function test_clock() {
        compare(S.clock(0), "0:00"); compare(S.clock(65.4), "1:05"); compare(S.clock(3725), "1:02:05"); compare(S.clock(NaN), "0:00")
    }
}
