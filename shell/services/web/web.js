.pragma library
// The dock's row of places: open them, or search in them with what is typed. `icon` is a 24x24 line drawing.

var PLACES = {
    spotify: { label: "Spotify", icon: "M12 2.5a9.5 9.5 0 1 0 0 19a9.5 9.5 0 1 0 0-19 M6.8 9.3c3.6-1 7.6-.6 10.6 1.1 M7.4 12.6c3-.8 6.2-.5 8.8 1 M8 15.7c2.3-.6 4.8-.4 6.9.8" },
    youtube: { label: "YouTube", icon: "M5 5.5h14a3 3 0 0 1 3 3v7a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3v-7a3 3 0 0 1 3-3z M10 9l5.2 3L10 15z" },
    lens: { label: "Lens", icon: "M3 8V6a3 3 0 0 1 3-3h2 M16 3h2a3 3 0 0 1 3 3v2 M3 16v2a3 3 0 0 0 3 3h2 M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8 M18.4 18.5h.2" },
    study: { label: "Study", icon: "M12 6.5C10 5 7 4.5 3 4.5v14c4 0 7 .5 9 2c2-1.5 5-2 9-2v-14c-4 0-7 .5-9 2z M12 6.5v14" },
    helper: { label: "the helper", icon: "M4 5h16v11h-8.5L7 20v-4H4z M8.5 9l2 1.7l-2 1.7 M13 12.4h3" },
    google: { label: "Google", icon: "M10.5 3.5a7 7 0 1 0 0 14a7 7 0 1 0 0-14 M15.7 15.7L21 21" }
};
var SHORT = { yt: "youtube", sp: "spotify", g: "google", ai: "helper" };
var CLASS = { spotify: /^spotify$/i, youtube: /^chrome-(www\.)?youtube\.com/i, study: /^obsidian$/i };

function item(id, q) { return { kind: "web", id: id, q: q, label: PLACES[id].label, icon: PLACES[id].icon }; }

// "ai how do I ..." goes to the local helper.
// "yt rain sounds" asks YouTube only; other words are searched for everywhere. only: nothing else should be offered.
function read(query) {
    var q = String(query || "").trim(), m = /^(yt|sp|g|ai)\s+(\S[\s\S]*)$/i.exec(q);
    if (m) return { only: true, places: [item(SHORT[m[1].toLowerCase()], m[2])] };
    return { only: false, places: (q ? ["google", "youtube", "spotify", "helper"] : []).map(function (id) { return item(id, q); }) };
}

// The window this place already has, or null. windows: [{ address, cls }]
function open(id, windows) { return (CLASS[id] && windows.filter(function (w) { return CLASS[id].test(w.cls || ""); })[0]) || null; }

function command(id, q, chrome) {
    var e = encodeURIComponent(q || "");
    if (id === "spotify") return q ? ["spotify", "spotify:search:" + e] : ["spotify"];
    if (id === "youtube") return [chrome, "--app=https://www.youtube.com/" + (q ? "results?search_query=" + e : "")];   // its own window, signed in as in Chrome
    if (id === "google") return [chrome, "https://www.google.com/search?q=" + e];
    return id === "study" ? ["obsidian"] : null;
}
