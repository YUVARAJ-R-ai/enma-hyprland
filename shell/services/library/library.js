.pragma library
// What the player's lists show: YouTube answers, videos on the disks, and what was played before.

function time(s) {   // 3725 -> 1:02:05
    s = Math.max(0, Math.floor(s || 0));
    var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, r = s % 60;
    return (h ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (r < 10 ? "0" : "") + r;
}

// yt-dlp prints one JSON object a line; anything that is not a video is left out.
function answers(text) {
    return String(text || "").split("\n").map(function (l) {
        var v; try { v = JSON.parse(l); } catch (e) { return null; }
        if (!v || !/^[\w-]{11}$/.test(v.id || "") || !v.title) return null;
        return { kind: "youtube", id: v.id, title: v.title, sub: [v.channel || v.uploader, v.duration ? time(v.duration) : "Live"].filter(Boolean).join(", "), art: "https://i.ytimg.com/vi/" + v.id + "/mqdefault.jpg" };
    }).filter(Boolean);
}

function videos(text) {
    var list; try { list = JSON.parse(text); } catch (e) { return []; }
    return (Array.isArray(list) ? list : []).map(function (v) {
        return { kind: "video", path: v.path, title: v.name, sub: (v.at >= 1 ? "Continue at " + time(v.at) + ", " : "") + v.folder, art: "" };
    });
}

// Newest first, each song once.
function remember(list, song, max) {
    if (!song || !song.title) return list;
    return [song].concat((list || []).filter(function (s) { return s.title !== song.title || s.artist !== song.artist; })).slice(0, max);
}
function from(app) { return /spotify/i.test(app || "") ? "spotify" : /chrom|firefox|youtube/i.test(app || "") ? "youtube" : "file"; }
