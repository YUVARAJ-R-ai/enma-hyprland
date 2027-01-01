import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./services/keys"
import "./modules/keys"

// The panel against the fake Zepher in every mode, and a program that is not there. One step at a time: `go` starts it,
// `see` looks once Zepher has answered.
ShellRoot {
    id: root
    QsTest { id: t }
    KeysContent { id: k; width: 500; height: 900 }
    FileView { id: mode; path: Quickshell.shellDir + "/mode"; blockWrites: true; printErrors: false }
    FileView { id: log; path: Quickshell.shellDir + "/calls"; blockLoading: true; printErrors: false }
    FileView { id: sent; path: Quickshell.shellDir + "/stdin"; blockLoading: true; printErrors: false }
    FileView { id: watching; path: Quickshell.shellDir + "/watching"; blockLoading: true; printErrors: false }
    FileView { id: proc; blockLoading: true; printErrors: false }
    function read(f) { f.reload(); f.waitForJob(); return f.text() }
    function calls() { return read(log).trim().split("\n") }
    function program(p) { Settings.user = { modules: { keys: { options: { program: p } } } } }
    function open(m) { KeyStore.open = false; mode.setText(m); mode.waitForJob(); KeyStore.open = true }
    function shown(m, code, text) { return { go: () => open(m), see: () => t.check("tst_keys_" + m, KeyStore.failed && KeyStore.failed.code === code && KeyStore.failed.text.indexOf(text) >= 0 && k.groups[0].keys.length === 1 && !k.canWrite && !k.canEdit, JSON.stringify(KeyStore.failed)) } }
    function st(m, write, edit, text) { return { go: () => open(m), see: () => t.check("tst_keys_" + m, KeyStore.failed === null && k.canWrite === write && k.canEdit === edit && (text ? k.st.text.indexOf(text) >= 0 : k.st.text === ""), JSON.stringify([KeyStore.failed, k.canWrite, k.canEdit, k.st.text])) } }
    function refused(m, code) { return { go: () => { open(m) }, then: () => KeyStore.run("remove", "OPENAI_API_KEY", "global", null), see: () => t.check("tst_keys_refused_" + m, KeyStore.noteCode === code && KeyStore.note !== "", KeyStore.noteCode) } }

    property double began: 0
    property int seen: 0
    property var steps: [
        { go: () => open("ok"), see: () => {
            t.check("tst_keys_ok", !KeyStore.failed && k.groups.length === 2 && k.groups[0].keys[0].name === "OPENAI_API_KEY" && k.groups[1].name === "demo-app" && k.canWrite, JSON.stringify([KeyStore.failed, k.groups]))
            t.check("tst_keys_only_looks", calls().filter(c => !/^key (status --json|list --json|watch)$/.test(c)).length === 0, calls().join("|"))
        } },
        { wait: 1500, go: () => { seen = calls().length }, see: () => t.check("tst_keys_watch_refreshes", calls().length >= seen + 2, calls().join("|")) },
        // half a typed key stays when a look at Zepher rebuilds the list
        { go: () => { k.openAdd(); k.nameField.text = "NEW_KEY"; k.valueField.text = "made up $(x) 'q'"; k.place = k.groups[1].id; KeyStore.refresh() },
          then: () => { t.check("tst_keys_typing_survives", k.valueField.text === "made up $(x) 'q'"); k.save("add") }, see: () => {
            const c = calls().find(x => x.indexOf("key add") === 0)
            t.check("tst_keys_add", c === "key add NEW_KEY --project 0123456789abcdef0123456789abcdef --json" && read(sent) === "made up $(x) 'q'\n", c + "|" + sent.text())
            t.check("tst_keys_value_is_nowhere_else", calls().join("|").indexOf("made up") < 0 && k.valueField.text === "" && k.form === "" && JSON.stringify([KeyStore.keys, KeyStore.status, KeyStore.note]).indexOf("made up") < 0)
        } },
        { go: () => { k.openAdd(); k.nameField.text = "TAKEN"; k.valueField.text = "two"; k.save("add") }, see: () => t.check("tst_keys_taken_keeps_the_value", KeyStore.noteCode === "already_exists" && k.valueField.text === "two", KeyStore.noteCode) },
        { go: () => k.save("replace"), see: () => t.check("tst_keys_then_replace", calls().indexOf("key replace TAKEN --global --json") > 0 && read(sent) === "two\n" && k.form === "" && KeyStore.note === "", calls().join("|")) },
        { go: () => { seen = calls().length; k.openAdd(); k.nameField.text = "--yes"; k.valueField.text = "x"; k.save("add") }, see: () => { t.check("tst_keys_bad_name_is_not_sent", !calls().some(c => c.indexOf("--yes --") >= 0)); k.reset(); t.check("tst_keys_closing_clears", k.valueField.text === "" && k.nameField.text === "") } },
        { go: () => KeyStore.run("allow", "OPENAI_API_KEY", "global", null, "", "claude,cursor"), see: () => t.check("tst_keys_allow", calls().indexOf("key allow OPENAI_API_KEY --agents claude,cursor --global --json") > 0) },
        { go: () => KeyStore.run("remove", "OPENAI_API_KEY", "global", null), see: () => t.check("tst_keys_remove", calls().indexOf("key remove OPENAI_API_KEY --yes --global --json") > 0) },
        shown("newer", "newer_version", "newer Zepher"), shown("old", "old", "Update Zepher"), shown("crash", "crash", "stopped"),
        shown("badjson", "bad", "could not be read"), shown("noout", "bad", "could not be read"), shown("wrongversion", "version", "Update OS Rise"), shown("missing", "missing", "not installed"),
        { go: () => { began = Date.now(); open("slow") }, see: () => t.check("tst_keys_slow", KeyStore.failed && KeyStore.failed.code === "slow" && KeyStore.failed.retry && Date.now() - began < 3000, JSON.stringify(KeyStore.failed) + (Date.now() - began)) },
        { go: () => { program("/nowhere/zepher"); open("ok") }, see: () => { t.check("tst_keys_no_such_program", KeyStore.failed && KeyStore.failed.code === "missing", JSON.stringify(KeyStore.failed)); program(Quickshell.shellDir + "/zepher") } },
        st("locked", false, true, "Unlock"), st("main_key_missing", false, false, "Restore"), st("keyring_unavailable", false, true, "not running"),
        refused("locked", "locked"), refused("busy", "busy"), refused("damaged", "damaged"),
        st("damaged", true, true, ""), st("empty", true, true, ""),
        { go: () => open("not_set_up"), see: () => t.check("tst_keys_not_set_up", k.st.setup === true && !k.canWrite) },
        { go: () => KeyStore.run("setup", ""), see: () => t.check("tst_keys_setup", calls().indexOf("key setup --json") > 0 && KeyStore.note === "") },
        { go: () => open("ok"), then: () => {}, wait: 300, see: () => { proc.path = "/proc/" + read(watching).trim() + "/stat"; t.check("tst_keys_watches_while_open", read(proc) !== "") } },
        { go: () => { KeyStore.open = false; seen = calls().length }, wait: 1300, see: () => t.check("tst_keys_closed_is_silent", read(proc) === "" && calls().length === seen, calls().slice(seen).join("|") + proc.text()) }
    ]
    property int at: -1
    property int phase: 0                // 1: started, 2: `then` done, waiting again
    property double since: 0
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            if (at < 0) { program(Quickshell.shellDir + "/zepher"); at = 0; return }
            const s = steps[at]
            if (!phase) { phase = 1; since = Date.now(); s.go(); return }
            if (KeyStore.looking || KeyStore.busy || Date.now() - since < (s.wait || 0)) return
            if (phase === 1 && s.then) { phase = 2; since = Date.now(); s.then(); return }
            s.see()
            phase = 0
            if (++at === steps.length) { stop(); t.done() }
        }
    }
}
