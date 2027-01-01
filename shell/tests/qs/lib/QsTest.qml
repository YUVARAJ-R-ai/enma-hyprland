import QtQuick

// Minimal assertion helper for isolated qs tests; tools/qs-test parses these lines.
QtObject {
    function check(name, cond, msg) {
        console.log((cond ? "TEST PASS " : "TEST FAIL ") + name + (cond ? "" : ": " + (msg || "")))
    }
    function done() { console.log("TEST DONE") }
}
