.pragma library
// Voice (spec 5.9): sarcastic (dry wit), plain, or off. {name} fills from vars.

var LINES = {
    agentDone:      ["{agent} finished.", "{agent} finished. Try to look surprised."],
    agentNeeds:     ["{agent} needs you.", "{agent} needs you. Apparently autonomy has limits."],
    nightwatch:     ["It's past bedtime.", "The night is dark and full of tabs. Bed."],
    diskWarn:       ["Disk {pct}% full.", "Disk {pct}% full. The Storehouse is filling with hoarded treasure."],
    diskCrit:       ["Disk {pct}% full. Clean up now.", "Disk {pct}% full. Something has to go, and it isn't me."],
    questDone:      ["Quest complete: {title}", "Quest complete: {title}. The System is mildly impressed."],
    levelUp:        ["Level up: {level}", "Level {level}. Don't let it go to your head."],
    abortInterrupt: ["Agents interrupted. Press again to stop them.", "Agents interrupted. Press again if you mean it."],
    abortKill:      ["Agents stopped.", "Agents stopped. Silence, finally."],
    ravens:         ["{n} ravens arrived.", "{n} ravens arrived while you were busy pretending to focus."]
};
var KEYS = Object.keys(LINES);

function line(key, tone, vars) {
    if (tone === "off" || !LINES[key]) return "";
    var t = LINES[key][tone === "sarcastic" ? 1 : 0];
    return t.replace(/\{(\w+)\}/g, function (m, k) { return vars && vars[k] !== undefined ? String(vars[k]) : ""; });
}
