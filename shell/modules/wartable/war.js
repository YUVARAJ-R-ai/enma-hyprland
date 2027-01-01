.pragma library
// War Table (spec 5.6): workspaces as territories. A territory glows blue when it holds the
// agents: Orca with an agent working, or the agent screen.

function isAgentScreen(w) { return /os-rise-agent/i.test(w.cls || "") || /^cage$/i.test(w.cls || ""); }
function isAgentWindow(w) { return /orca/i.test(w.cls || "") || isAgentScreen(w); }

function territories(workspaces, counts) {
    var working = (counts && counts.working) || 0;
    return (workspaces || []).filter(function (w) { return w.id > 0; })
        .sort(function (a, b) { return a.id - b.id; })
        .map(function (w) {
            var wins = w.windows || [];
            var agent = wins.some(isAgentScreen)
                || (working > 0 && wins.some(isAgentWindow));
            return { id: w.id, windows: wins, agent: agent };
        });
}

function grid(n) {
    var cols = Math.max(1, Math.ceil(Math.sqrt(Math.max(1, n))));
    return { cols: cols, rows: Math.max(1, Math.ceil(Math.max(1, n) / cols)) };
}
