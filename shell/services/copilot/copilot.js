.pragma library
// What the helper is told, and what is done with its answer. It only ever writes text: nothing here runs a command.

var KINDS = [
    { id: "command", label: "Command", hint: "What do you want to do? You get the command", max: 400,
      tries: ["Files bigger than 1 GB under this folder", "Which program uses port 3000", "Unpack notes.tar.gz into a new folder"] },
    { id: "explain", label: "Explain or fix", hint: "Select an error or code anywhere, then ask about it", max: 700,
      tries: ["What does this error mean, and how do I fix it", "What does this code do", "Where is the bug in this"] },
    { id: "code", label: "Code", hint: "Describe a small function, script, regex or query", max: 1200,
      tries: ["Python function that groups a list of dicts by a key", "Regex for a date like 2026-12-29", "SQL: the newest order of every customer"] },
    { id: "git", label: "Git", hint: "Ask about the folder below, or let it write the commit message", max: 500,
      tries: ["Undo my last commit but keep the changes", "Write a commit message for my changes", "How do I finish this merge"] }
];
var HOME = "The person is at their own computer: NixOS Linux, zsh, no network. ";
var SHELL = "Rules for commands:\n"
    + "- Paths the person names are relative to the current folder: \"logs\" is ./logs, never /var/log. Without a named place, use the current folder.\n"
    + "- Print results to the screen. Do not save, pack, move or delete anything that was not asked for.\n"
    + "- Installed: find grep awk sed sort uniq xargs du df tar jq git curl ip ss journalctl systemctl. Use them directly. For anything else: nix-shell -p NAME. Never apt or pip, and never sudo npm or sudo pip.\n";
var SYSTEM = {
    command: HOME + "You write shell commands.\nAnswer with one ```sh block holding the simplest command that does exactly what was asked, nothing more. After it, explain the parts in at most three short lines.\n" + SHELL
        + "- If it deletes or overwrites, say \"This changes files\" in the explanation.\n\nExamples:\n"
        + "Q: how many error lines are in all .log files under var, one total\n```sh\nfind var -name '*.log' -exec cat {} + | grep -c error\n```\n"
        + "Q: biggest 5 files here\n```sh\nfind . -type f -printf '%s %p\\n' | sort -rn | head -5\n```\n"
        + "Q: rename all .txt in docs to .md\n```sh\nfor f in docs/*.txt; do mv -- \"$f\" \"${f%.txt}.md\"; done\n```\n"
        + "Q: field \"port\" inside \"server\" in conf.json\n```sh\njq -r '.server.port' conf.json\n```",
    explain: HOME + "You explain errors and code to a programmer. Say the cause in one or two short sentences, then the fix. Put commands or corrected code in a code block with its language. If you are not sure, say so and say what to check. Be brief.\n" + SHELL,
    code: HOME + "You write small, correct pieces of code. Answer with one code block marked with its language, using only the standard library unless asked otherwise. Handle empty input. After it, at most two short sentences.",
    git: HOME + "You help with git in the repository described below the question. Give the exact commands in one ```sh block, then what they do in at most three short lines. Prefer the way that loses nothing; if work can be lost, say \"This can lose work\". When asked for a commit message, answer only with the message in a ```text block: a first line under 70 characters in the imperative, and a short body only if it helps."
};
function kind(id) { return KINDS.find(function (k) { return k.id === id; }) || KINDS[0]; }

var ROOM = 9000;   // letters of selected text that fit beside a question and its answer
function question(words, selection, repo) {
    var t = String(words || "").trim();
    if (selection) t += "\n\nThe selected text:\n<<<\n" + (selection.length > ROOM ? selection.slice(0, ROOM / 2) + "\n[...]\n" + selection.slice(-ROOM / 2) : selection) + "\n>>>";
    if (repo) t += "\n\nThe repository now:\n<<<\n" + repo + "\n>>>";
    return t;
}
// turns: [{ role, content }], the newest question last. Only the exchange before it goes along: a small memory fills up.
function body(id, turns) {
    var past = turns.slice(-3).map(function (t, i, a) { return i === a.length - 1 ? t : { role: t.role, content: t.content.slice(0, 2500) }; });
    return JSON.stringify({ messages: [{ role: "system", content: SYSTEM[id] || SYSTEM.command }].concat(past),
        stream: true, temperature: 0, max_tokens: kind(id).max, cache_prompt: true, chat_template_kwargs: { enable_thinking: false } });
}
// One line of the server's stream -> { text, end }, or null.
function piece(line) {
    line = line.trim();   // Quickshell glues the blank line between two pieces to the front of the next one
    if (line.indexOf("data: {") !== 0) return null;
    try {
        var v = JSON.parse(line.slice(6));
        if (v.error) return { text: "", end: "error" };
        var c = v.choices && v.choices[0];
        return c ? { text: (c.delta && c.delta.content) || "", end: c.finish_reason || "" } : null;
    } catch (e) { return null; }
}
// Markdown -> [{ code, lang, text }]. A block that is still being written counts as code.
function blocks(answer) {
    var out = [], cur = { code: false, lang: "", lines: [] };
    function push() {
        var t = cur.lines.join("\n").replace(/^\n+|\s+$/g, "");
        if (!cur.code) t = t.replace(/^#{1,4} +/gm, "").replace(/\*\*([^*\n]+)\*\*/g, "$1").replace(/`([^`\n]+)`/g, "$1").replace(/^(\s*)[*-] +/gm, "$1• ");
        if (t) out.push({ code: cur.code, lang: cur.lang, text: t });
    }
    String(answer || "").split("\n").forEach(function (l) {
        var f = /^\s*```\s*([\w+#.-]*)\s*$/.exec(l);
        if (!f) { cur.lines.push(l); return; }
        push();
        cur = { code: !cur.code, lang: cur.code ? "" : f[1].toLowerCase(), lines: [] };
    });
    push();
    return out;
}
function isShell(b) { return b.code && /^(sh|bash|zsh|shell|console)$/.test(b.lang); }
// Commands that lose things if they are wrong. A reminder to read, not a guard: the person presses Enter.
function risky(cmd) {
    return /\brm\b|\bdd\b|\bmkfs|\bshred\b|\btruncate\b|\bwipefs|-delete\b|\bsed\b[^|;]*\s-i|\bgit\s+(reset\s+--hard|clean|checkout\s+(--|\.)|restore|branch\s+-D|stash\s+(drop|clear))|\bgit\b.*\s(--force|-f)\b|(curl|wget)[^|]*\|\s*(sudo\s+)?(ba|z)?sh\b|\bch(mod|own)\s+-R|\bmv\b|(^|[^>&0-9])>\s*[^>&\s]/.test(cmd) || /\bsudo\b/.test(cmd);
}
// What may be typed into a terminal: no escape codes, so a pasted text can never press Enter or end the paste.
function typed(cmd) { return String(cmd).replace(/^\$ /gm, "").replace(/[\x00-\x08\x0b-\x1f\x7f-\x9f]/g, "").replace(/\s+$/, ""); }
