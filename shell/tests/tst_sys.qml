import QtQuick
import QtTest
import "../services/sys/sys.js" as S

TestCase {
    name: "sys"
    function test_cpu_usage_from_two_samples() {
        const a = S.cpu(null, "cpu  100 0 100 800 0 0 0 0 0 0\ncpu0 1 2 3")
        compare(a.usage, null)
        const b = S.cpu(a.snap, "cpu  150 0 150 900 0 0 0 0 0 0\n")
        fuzzyCompare(b.usage, 0.5, 0.001)
    }
    function test_mem() {
        const m = S.mem("MemTotal:       16000000 kB\nMemFree: 1 kB\nMemAvailable:    4000000 kB\nSwapTotal: 8000000 kB\nSwapFree: 6000000 kB\n")
        compare(m, { total: 16000000, used: 12000000, swapTotal: 8000000, swapUsed: 2000000 })
    }
    function test_net_rates_skip_lo() {
        const t1 = "Inter-|\n face |bytes\n    lo: 999 0 0 0 0 0 0 0 999 0 0 0 0 0 0 0\n  wlan0: 1000 0 0 0 0 0 0 0 500 0 0 0 0 0 0 0\n"
        const t2 = "    lo: 9999 0 0 0 0 0 0 0 9999 0 0 0 0 0 0 0\n  wlan0: 3000 0 0 0 0 0 0 0 1500 0 0 0 0 0 0 0\n"
        const a = S.net(null, t1, 0)
        compare(a.rx, 0)
        const b = S.net(a.snap, t2, 2000)
        compare(b.rx, 1000); compare(b.tx, 500)
    }
    function test_temp() { compare(S.tempC("54321\n"), 54.3); compare(S.tempC("x"), null) }
}
