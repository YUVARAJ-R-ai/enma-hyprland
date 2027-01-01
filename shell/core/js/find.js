.pragma library
// How well a name fits the typed (lowercase) words: 0 the same, 1 starts with it, 2 a word does, 3 contains it, 4 only its letters in order, -1 no.
function score(label, q) {
    var a = String(label || "").toLowerCase();
    if (!q) return 5;
    if (a === q) return 0;
    if (a.indexOf(q) === 0) return 1;
    if (a.split(/[^a-z0-9]+/).some(function (w) { return w.indexOf(q) === 0; })) return 2;
    if (a.indexOf(q) !== -1) return 3;
    var i = 0;
    for (var k = 0; k < a.length && i < q.length; k++) if (a[k] === q[i]) i++;
    return i === q.length ? 4 : -1;
}
