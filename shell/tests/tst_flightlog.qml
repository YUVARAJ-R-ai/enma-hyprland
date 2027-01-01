import QtQuick
import QtTest
import "../services/flightlog/flightlog.js" as F

TestCase {
    name: "flightlog"
    function test_entry_roundtrip() {
        const e = F.entry("commit", "fix: x", { repo: "scora" }, 1000)
        compare(e, { t: 1000, kind: "commit", text: "fix: x", repo: "scora" })
        compare(F.parse(F.serialize(e) + "\n{bad\n\n" + F.serialize(F.entry("drift", "YouTube", {}, 2000)) + "\n").map(x => x.kind), ["commit", "drift"])
    }
    function test_unknown_kind_becomes_system() { compare(F.entry("zzz", "a", {}, 1).kind, "system") }
    function test_month_file_and_expiry() {
        const now = new Date(2026, 10, 18, 12).getTime()
        compare(F.monthFile(now), "flightlog-2026-11.jsonl")
        compare(F.expired(["flightlog-2026-11.jsonl", "flightlog-2026-09.jsonl", "flightlog-2026-08.jsonl", "flightlog-2025-12.jsonl", "notes.txt"], now, 3),
                ["flightlog-2026-08.jsonl", "flightlog-2025-12.jsonl"])
    }
    function test_a_new_day_starts_empty() {
        const y = F.entry("drift", "a", {}, new Date(2026, 10, 17, 23, 59).getTime())
        compare(F.add([y], F.entry("drift", "b", {}, y.t + 30000)).map(e => e.text), ["a", "b"])
        compare(F.add([y], F.entry("drift", "b", {}, y.t + 120000)).map(e => e.text), ["b"])
    }
    function test_day_filter_sorted() {
        const now = new Date(2026, 10, 18, 20).getTime()
        const y = new Date(2026, 10, 17, 23).getTime(), a = new Date(2026, 10, 18, 9).getTime(), b = new Date(2026, 10, 18, 8).getTime()
        compare(F.day([{ t: a, kind: "x" }, { t: y, kind: "y" }, { t: b, kind: "z" }], now).map(e => e.kind), ["z", "x"])
    }
}
