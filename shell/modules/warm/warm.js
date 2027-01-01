.pragma library
// What to start hidden after login. Nothing at all with under 3 GB available (design section 6).
var NEEDED_KB = 3 * 1024 * 1024;

function available(meminfo) {
    var m = /^MemAvailable:\s+(\d+) kB/m.exec(meminfo || "");
    return m ? Number(m[1]) : 0;
}

// -> list of [program, arguments...]
function commands(opts, meminfo) {
    if (available(meminfo) < NEEDED_KB) return [];
    var out = [];
    if (opts.files) out.push(["thunar", "--daemon"]);
    // Without the second flag Chrome quits at once when it has no window.
    if (opts.chrome) out.push(["google-chrome-stable", "--no-startup-window", "--keep-alive-for-test"]);
    return out;
}
