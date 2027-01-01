import QtQuick
import Quickshell
import "./core"
import "./lib"
import "./services/agents"
import "./services/notifs"
import "./modules/agents"

ShellRoot {
    QsTest { id: t }
    ApprovalContent { id: a }
    Timer {
        interval: 300; running: true
        onTriggered: {
            t.check("tst_agents_default_own_screen", Agents.ownScreen)
            t.check("tst_agents_prompt_hidden", !a.asking)
            Agents.requestApproval("r1", "claude-code-1a2b", "type_text", "kitty", false)
            t.check("tst_agents_prompt_shows", a.asking && a.req.agent === "claude-code-1a2b")
            Agents.approve()
            t.check("tst_agents_prompt_answered", !a.asking && Agents.decisionOf("r1") === "approved")
            t.check("tst_agents_withdraw", Agents.requestApproval("r2", "codex-1", "open", "poweroff", false) === "pending" && Agents.withdraw("r2") === "unknown" && !a.asking)
            Agents.maxAge = 300
            Agents.requestApproval("r3", "codex-1", "open", "x", false)
            Agents.requestApproval("r4", "codex-2", "open", "y", false)
            late.start()
        }
    }
    Timer { id: late; interval: 900; onTriggered: { t.check("tst_agents_dead_questions_go", Agents.pending.length === 0, Agents.pending.length); t.done() } }
}
