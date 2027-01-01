import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/copilot"

// A conversation with a made-up server: what is sent, what is kept, and what is taken back. Nothing is started.
ShellRoot {
    id: root
    property var ran: []
    QsTest { id: t }
    Connections { target: Copilot; function onRan(c) { root.ran = root.ran.concat([c]) } }
    function say(text, end) { Copilot.heard("data: " + JSON.stringify({ choices: [{ delta: { content: text }, finish_reason: end || null }] })) }
    Timer {
        interval: 300; running: true
        onTriggered: {
            Copilot.dryRun = true
            Copilot.selected = "Traceback: boom"
            Copilot.ask("list files")
            t.check("tst_helper_selection_stays_out", Copilot.busy && ran[0].indexOf("boom") < 0)
            Copilot.ask("second while busy")
            t.check("tst_helper_one_at_a_time", ran.length === 1 && Copilot.asked === "list files")
            say("```sh\nl"); say("s\n```"); Copilot.finish()
            t.check("tst_helper_answer_kept", !Copilot.busy && Copilot.turns.length === 2 && Copilot.answer === "```sh\nls\n```", Copilot.answer)
            Copilot.ask("only hidden ones"); Copilot.stop()
            t.check("tst_helper_unanswered_is_taken_back", ran[1].indexOf("list files") > 0 && Copilot.turns.length === 2)
            Copilot.choose("explain")
            t.check("tst_helper_new_kind_starts_clean", Copilot.turns.length === 0 && Copilot.asked === "" && Copilot.withSelected)
            Copilot.ask("why")
            t.check("tst_helper_selection_goes_along", ran[2].indexOf("Traceback: boom") > 0)
            say("Because", "length"); Copilot.finish()
            t.check("tst_helper_says_it_was_cut", Copilot.cut)
            Copilot.folders = ["/a", "/b"]; Copilot.type("ls\u001b[201~\n")
            t.check("tst_helper_types_only_text", ran[3][1] === "ls[201~" && ran[3][2] === "/a", JSON.stringify(ran[3]))
            t.done()
        }
    }
}
