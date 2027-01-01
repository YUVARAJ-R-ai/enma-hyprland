.pragma library
// Night watch hours (spec 5.9): from bedtime until the morning. Times are "HH:MM", local.

function mins(t) { var m = /^(\d{1,2}):(\d{2})$/.exec(String(t || "")); return m ? Number(m[1]) * 60 + Number(m[2]) : null; }

function isNight(bedtime, wake, now) {
    var b = mins(bedtime), w = mins(wake), n = now.getHours() * 60 + now.getMinutes();
    if (b === null || w === null) return false;
    return b > w ? (n >= b || n < w) : (n >= b && n < w);
}
