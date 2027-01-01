import QtQuick
import QtTest
import "../services/night/night.js" as N

TestCase {
    name: "night"
    function at(h, m) { return new Date(2026, 10, 18, h, m, 0) }
    function test_is_night_across_midnight() {
        verify(!N.isNight("23:30", "07:00", at(22, 0)))
        verify(N.isNight("23:30", "07:00", at(23, 30)))
        verify(N.isNight("23:30", "07:00", at(2, 0)))
        verify(!N.isNight("23:30", "07:00", at(7, 0)))
        verify(N.isNight("21:00", "23:00", at(22, 0)))      // same-day window
        verify(!N.isNight("bad", "07:00", at(2, 0)))
    }
}
