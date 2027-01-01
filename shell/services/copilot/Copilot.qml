pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "copilot.js" as C

// The local helper: a small model on this computer, awake only while it is used. It writes text and nothing else.
// It listens on a private socket file, not a port, so no web page or other person can reach it. Nothing is saved.
Singleton {
    id: root

    readonly property var opts: (Settings.module("shape") || { options: {} }).options
    readonly property string sock: Paths.runtime + "/helper-" + Quickshell.processId + ".sock"   // its own: a test copy must not take this one's
    property string kind: "command"
    property var turns: []               // [{ role, content }] of this conversation
    property string asked: ""            // the words shown above the answer
    property string answer: ""
    property string trouble: ""
    property bool cut: false             // the answer ran out of room
    property bool busy: false
    property bool ready: false           // the model is in memory and answering
    readonly property bool awake: server.running
    property string selected: ""         // text selected anywhere on the screen
    property bool withSelected: false
    property var folders: []             // of the open terminals, the last used first
    property int folderAt: 0
    readonly property string folder: folders[folderAt] || ""
    property bool dryRun: false
    property string sending: ""
    signal ran(var cmd)

    // ---- what goes along ----
    function look() { if (dryRun) return; selection.running = true; places.running = true }   // the page came on screen
    function choose(id) { if (busy || kind === id) return; kind = id; withSelected = id === "explain" && selected !== ""; forget() }
    function forget() { stop(); turns = []; asked = ""; answer = ""; trouble = ""; cut = false }
    function nextFolder() { if (folders.length) folderAt = (folderAt + 1) % folders.length }
    Process {
        id: selection
        command: ["timeout", "2", "wl-paste", "--primary", "--no-newline", "--type", "text"]
        stdout: StdioCollector { onStreamFinished: { root.selected = text.trim(); root.withSelected = root.kind === "explain" && root.selected !== "" } }
    }
    Process {
        id: places
        command: [Paths.python, Paths.services + "/copilot/around.py", "folders"]
        stdout: StdioCollector { onStreamFinished: { const was = root.folder; try { root.folders = JSON.parse(text) } catch (e) { root.folders = [] } root.folderAt = Math.max(0, root.asked ? root.folders.indexOf(was) : 0) } }
    }

    // ---- asking ----
    function ask(words) {
        const w = String(words || "").trim()
        if (!w || busy) return
        busy = true; asked = w; answer = ""; trouble = ""; cut = false
        if (kind === "git" && folder && !dryRun) { repo.command = [Paths.python, Paths.services + "/copilot/around.py", "git", folder]; repo.running = true }
        else send("")
    }
    Process { id: repo; stdout: StdioCollector { onStreamFinished: if (root.busy) root.send(text.trim()) } }
    function send(about) {
        turns = turns.concat([{ role: "user", content: C.question(asked, withSelected ? selected : "", about) }])
        sending = C.body(kind, turns)
        ran(sending)
        wake()
        if (!dryRun && busy) talk.running = true
    }
    function stop() { if (!busy) return; talk.running = false; repo.running = false; finish() }
    function finish() {
        if (!busy) return
        busy = false
        // A question without an answer is taken back, so the next one doesn't trip over it.
        turns = answer ? turns.concat([{ role: "assistant", content: answer }]) : turns.slice(0, -1)
        rest.restart()
    }
    function heard(line) {
        const p = C.piece(line)
        if (!p || !busy) return
        ready = true
        if (p.end === "error") { trouble = "The helper lost its thread. Try a shorter question."; return }
        answer += p.text
        if (p.end === "length") cut = true
    }
    Process {
        id: talk
        stdinEnabled: true
        // Waits up to 90 seconds for the model to be in memory, then streams.
        command: ["sh", "-c", 'i=0; until curl -sf -o /dev/null --max-time 2 --unix-socket "$1" http://helper/health; do i=$((i+1)); [ $i -gt 300 ] && exit 9; sleep .3; done; exec curl -sN --unix-socket "$1" -H "Content-Type: application/json" --data-binary @- http://helper/v1/chat/completions', "sh", root.sock]
        onStarted: { write(root.sending); root.sending = ""; stdinEnabled = false }
        stdout: SplitParser { onRead: line => root.heard(line) }
        onExited: code => {
            stdinEnabled = true
            if (!root.busy) return
            if (!root.answer && !root.trouble) root.trouble = code === 9 ? "The helper did not wake up in time. Try again." : "No answer came back. Try again."
            root.finish()
        }
    }

    // ---- the model in memory ----
    function wake() {
        rest.restart()
        if (dryRun || server.running) return
        trouble = ""
        server.running = true
    }
    Process {
        id: server
        property bool dozing: false
        // Needs the model's size and 2.2 GB more (without --cache-ram it keeps 160 MB of every question, up to 8 GB); dies with the cockpit; polite to everything else.
        command: ["sh", "-c", '[ -r "$2" ] || exit 4; need=$(( $(stat -Lc %s "$2") / 1024 + 2200000 )); free=$(awk "/^MemAvailable/ { print \\$2 }" /proc/meminfo); [ "$free" -gt "$need" ] || exit 3; mkdir -p "${3%/*}"; for s in "${3%/*}"/helper-*.sock; do p=${s##*-}; [ -d "/proc/${p%.sock}" ] || rm -f "$s"; done; rm -f "$3"; umask 077; exec setpriv --pdeathsig TERM nice -n 10 "$1" -m "$2" --host "$3" -t 6 -c 8192 -np 1 --cache-ram 512 --jinja --no-webui >/dev/null 2>&1',
            "sh", Paths.llama, Paths.helperModel, root.sock]
        onExited: code => {
            root.ready = false
            if (dozing && root.busy) { dozing = false; running = true; return }   // asked just as it went to sleep
            dozing = false
            Quickshell.execDetached(["rm", "-f", root.sock])
            if (code === 4) root.trouble = "The model file is missing: " + Paths.helperModel
            else if (code === 3) root.trouble = "Not enough free memory for the helper right now. Close something big, like a browser, and try again."
            else if (root.busy) root.trouble = "The helper stopped. Try again."
            if (root.busy) { talk.running = false; root.finish() }
        }
    }
    Timer { id: rest; interval: 60000 * (root.opts.helperRest || 5); onTriggered: if (root.busy) restart(); else if (server.running) { server.dozing = true; server.running = false } }   // idle: its memory comes back

    // ---- the two buttons under a command ----
    function copy(text) { ran(["wl-copy"]); if (!dryRun) Quickshell.clipboardText = text }
    // Types it into a new terminal in the folder shown; the person presses Enter.
    function type(text) {
        const file = Paths.runtime + "/typed-" + Date.now()
        ran(["type", C.typed(text), folder])
        if (dryRun) return
        hand.command = ["sh", "-c", 'umask 077; mkdir -p "$(dirname "$1")"; cat > "$1"; exec "$2" "$3" type "$1" "$4"', "sh", file, Paths.python, Paths.services + "/copilot/around.py", folder]
        hand.text = C.typed(text)
        hand.running = true
    }
    Process {
        id: hand
        property string text: ""
        stdinEnabled: true
        onStarted: { write(text); text = ""; stdinEnabled = false }
        onExited: code => { stdinEnabled = true; if (code !== 0) root.trouble = "The terminal did not open. Copy the command instead." }
    }
}
