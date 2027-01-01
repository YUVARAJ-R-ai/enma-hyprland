.pragma library
// What the cockpit shows of Hunter: hunter.py's answer, aged. Level, rank and streak are the server's, never worked out here.

var DAY = 86400000, MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];

function pad(n) { return (n < 10 ? "0" : "") + n; }
function dayKey(t) { var d = new Date(t); return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); }
function date(t) { var d = new Date(t); return d.getDate() + " " + MONTHS[d.getMonth()]; }
function clock(t, h24) { var d = new Date(t), h = d.getHours(); return (h24 ? pad(h) : (h % 12 || 12)) + ":" + pad(d.getMinutes()) + (h24 ? "" : h < 12 ? " AM" : " PM"); }
function rupees(paise) {
    var n = Math.abs(paise), whole = String(Math.floor(n / 100)), rest = n % 100;
    var head = whole.slice(0, -3).replace(/\B(?=(\d\d)+$)/g, ",");   // 1,20,000
    return (paise < 0 ? "-" : "") + "₹" + (head ? head + "," : "") + whole.slice(-3) + (rest ? "." + pad(rest) : "");
}

// Counts and lists are about one day: a part from an earlier day says nothing about today.
function today(part, now) { return part && part.on === dayKey(now) && now - part.at < DAY ? part.v : null; }

// quests: what can still be done and reported. list: also what waits for the owner's OK.
// stale: today's quests are not known. offline: nothing worth showing.
function view(s, now, h24) {
    s = s || {};
    var parts = s.parts || {}, h = parts.hunter, q = today(parts.quests, now), queue = s.queue || [], reported = {};
    if (h && now - h.at > 7 * DAY) h = null;
    queue.forEach(function (e) { if (e.kind === "done" && e.state !== "aside") reported[e.quest] = true; });
    var list = (q ? q.today : []).map(function (t) {
        return { id: t.id, title: t.title, difficulty: t.difficulty, xp: t.xp, important: t.important, time: (t.due_time || "").slice(0, 5), late: !!t.due_date && t.due_date < dayKey(now),
                 state: t.reported_at ? "waiting" : reported[t.id] ? "unsent" : "open" };
    });
    var open = list.filter(function (t) { return t.state === "open"; }), hidden = q ? Math.max(0, q.today_total - q.today.length) : 0;
    var last = Math.max(h ? h.at : 0, parts.quests ? parts.quests.at : 0), sameDay = last && dayKey(last) === dayKey(now), hv = h ? h.v : null, hToday = today(h, now);
    var all = Object.keys(parts).map(function (k) { return parts[k].at; });
    return {
        connected: !!s.connected, offline: !hv, stale: !q,
        level: hv ? hv.level : 0, rank: hv ? hv.rank : "", xp: hv ? hv.xp : 0, xpNeeded: hv ? hv.xp_needed : 0, gold: hv ? hv.gold : 0,
        streak: hToday && hToday.streak_state !== "broken" ? hToday.streak : 0, streakEnds: !!hToday && hToday.streak_state === "ends_today",
        quests: open, list: list, left: open.length + hidden, hidden: hidden, done: q ? q.done : 0,
        money: today(parts.finance, now), moneyAsOf: parts.finance && last - parts.finance.at > 60000 ? "as of " + clock(parts.finance.at, h24) : "", workouts: today(parts.workouts, now),
        asOf: hv && !sameDay ? "as of " + date(h.at) : last && now - last > 30 * 60000 ? "as of " + clock(last, h24) : "",
        silent: s.connected && !hv && all.length ? "Hunter has not answered since " + date(Math.max.apply(null, all)) + "." : "",
        queue: queue.filter(function (e) { return e.kind !== "done" || e.state !== "waiting"; }), canQuest: !!s.canQuest, canMoney: !!s.canMoney
    };
}

// Seconds until the next try, 0 for the next usual time. again: from hunter.py, -1 means step by step.
var STEPS = [5, 15, 30, 60];
function wait(again, tries) { return again > 0 ? again : again < 0 && tries < STEPS.length ? STEPS[tries] : 0; }

// News as words. Finished quests and new levels have lines of their own (voice.js).
function words(e) {
    var n = (e.titles || []).length;
    if (e.kind === "waiting") return n === 1 ? "“" + e.titles[0] + "” is waiting for your OK in Hunter" : n + " quests are waiting for your OK in Hunter";
    if (e.kind === "streak") return "Open Hunter today, or your streak of " + e.days + (e.days === 1 ? " day" : " days") + " ends";
    if (e.kind === "broken") return "Your Hunter streak has ended. A new one starts today";
    if (e.kind === "money") return e.count + (e.count === 1 ? " expense is" : " expenses are") + " waiting for your OK in Hunter";
    return e.text || "";
}
