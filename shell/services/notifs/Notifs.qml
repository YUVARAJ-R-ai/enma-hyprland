pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../../core"
import "../hypr"
import "../focus"
import "../pomodoro"
import "../flightlog"
import "../orca"
import "../hunter"
import "../storage"
import "../voice/voice.js" as V
import "../hunter/hunter.js" as H
import "notifs.js" as N

// The cockpit's notification server (replaces swaync). Every message is classified, routed to a
// delivery style (spec 5.2) and kept in the history the Ledger and Flight Log show (5.3).
// Raven Roost holds non-urgent mail while you focus and delivers one scroll at the next break.
Singleton {
    id: root

    readonly property var opts: (Settings.module("notify") || { options: {} }).options
    readonly property var styles: ({ app: opts.appStyle || "raven", person: opts.personStyle || "raven", agent: opts.agentStyle || "raven" })
    readonly property var rules: ({
        agentApps: N.DEFAULT_RULES.agentApps,
        peopleApps: Array.isArray(opts.peopleApps) ? opts.peopleApps : N.DEFAULT_RULES.peopleApps,
        urgentPeople: Array.isArray(opts.urgentPeople) ? opts.urgentPeople : []
    })
    readonly property string tone: ((Settings.module("personality") || { options: {} }).options.voice) || "sarcastic"
    property bool dnd: false
    property string agentMode: "normal"   // normal | quiet | held (set by loadouts)
    property var held: []
    property var history: []          // newest first, capped at 200
    property int seq: 0
    readonly property var ledger: N.ledger(history)
    readonly property string summary: N.summaryLine(ledger)
    signal delivered(var item)        // show now, in item.style
    signal ravens(var scroll)         // the held scroll, at a break

    function ingest(n) {
        const c = N.classify(n, rules)
        const item = { id: ++seq, t: Date.now(), kind: c.kind, urgent: c.urgent, style: "",
                       appName: n.appName || "", summary: n.summary || "", body: n.body || "",
                       actions: n.actions || [], hasReply: !!n.hasReply, ref: n.ref || null, go: n.go || null, desktop: n.desktop || "" }
        const gone = history.slice(199)
        history = [item].concat(history.slice(0, 199))
        gone.forEach(i => { if (i.ref) i.ref.expire() })   // off the list: tell its app, or it stays in memory
        send(item)
        return item
    }
    function send(item) {
        const r = N.route(item, styles, { focused: Focus.focused || Pomodoro.holding, dnd: dnd, agentMode: agentMode })
        item.style = r.style
        FlightLog.log("notif", item.appName + ": " + item.summary, { kind: item.kind })
        held = held.filter(i => i.id !== item.id).concat(r.hold ? [item] : [])
        if (!r.hold) delivered(item)
    }
    // Its app changed a message it sent before (the next song, a download's progress). A new title is news and shows again.
    function renew(id) {
        const was = find(id), n = was && was.ref
        if (!n) return
        const c = N.classify({ appName: was.appName, summary: n.summary, body: n.body, urgency: n.urgency, hints: n.hints }, rules)
        const item = Object.assign({}, was, { summary: n.summary, body: n.body, actions: n.actions.map(a => a.text), urgent: c.urgent })
        if (item.summary === was.summary) {
            history = history.map(i => i.id === id ? item : i)
            held = held.map(i => i.id === id ? item : i)
            return
        }
        item.t = Date.now()
        history = [item].concat(history.filter(i => i.id !== id))
        send(item)
    }
    function system(kind, appName, summary, body, urgent, go) {
        return ingest({ appName: appName, summary: summary, body: body, urgency: urgent ? 2 : 1, hints: { "x-os-rise-kind": kind }, go: go })
    }
    function release(reason) {
        if (!held.length) return
        const s = N.scroll(held)
        s.items = held
        s.reason = reason
        s.title = V.line("ravens", tone, { n: s.count }) || (s.count + " ravens")
        held = []
        ravens(s)
    }
    function find(id) { return history.find(i => i.id === id) }
    function dismiss(id) {
        const i = find(id)
        if (i && i.ref) i.ref.dismiss()
        history = history.filter(x => x.id !== id)
    }
    function invoke(id, index) {
        const i = find(id)
        if (i && i.ref && i.ref.actions[index]) i.ref.actions[index].invoke()
    }
    // "View": go to where it came from. Most apps only blink when asked, so the cockpit also switches to their window itself.
    // go: { agent: <Orca terminal> } or { panel: <a cockpit panel> }
    function open(id, index) {
        const i = find(id)
        if (!i) return
        if (i.go && i.go.panel) { Bus.send(i.go.panel, "open"); return }
        if (i.go && i.go.agent) { Orca.focus(i.go.agent); return }
        invoke(id, index >= 0 ? index : 0)
        const rule = i.kind === "agent" ? N.windowRule("orca", "orca-ide") : N.windowRule(i.appName, i.desktop)
        if (rule && Paths.inHyprland) Hypr.dispatch("focuswindow " + rule)
    }
    function reply(id, text) { const i = find(id); if (i && i.ref && i.hasReply) i.ref.sendInlineReply(text) }
    function clearAll() { history.forEach(i => { if (i.ref) i.ref.dismiss() }); history = []; held = [] }

    // Orca reports a finished agent itself too, a moment before or after the cockpit does. The cockpit's knows the terminal: keep that one.
    property double lastAgent: 0
    property var doubles: []
    Timer {
        id: sort
        interval: 1500
        onTriggered: {
            const all = root.doubles
            root.doubles = []
            all.forEach(d => { if (Math.abs(root.lastAgent - d.t) < 4000) { if (d.n.ref) d.n.ref.dismiss() } else root.take(d.n) })
        }
    }
    function take(n) {
        const id = ingest(n).id
        if (!n.ref) return
        let due = false                   // one change arrives as several signals
        const changed = () => { if (!due) { due = true; Qt.callLater(() => { due = false; root.renew(id) }) } }
        n.ref.summaryChanged.connect(changed)
        n.ref.bodyChanged.connect(changed)
        n.ref.actionsChanged.connect(changed)
        n.ref.closed.connect(() => { const i = root.find(id); if (i) i.ref = null })
    }

    NotificationServer {
        keepOnReload: false
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true
            // qmllint disable unresolved-type
            const acts = n.actions.map(a => a.text)
            // qmllint enable unresolved-type
            const m = { appName: n.appName, summary: n.summary, body: n.body, urgency: n.urgency, hints: n.hints,
                        actions: acts, hasReply: n.hasInlineReply, ref: n, desktop: n.desktopEntry }
            if (n.appName.toLowerCase() !== "orca") { root.take(m); return }
            n.closed.connect(() => { m.ref = null })
            root.doubles = root.doubles.concat([{ t: Date.now(), n: m }])
            sort.restart()
        }
    }

    // Breaks, when the ravens land: a workspace switch or leaving focus, or the break of a Pomodoro. The Gate calls release() on lock.
    Connections { target: Hypr; function onWorkspaceSwitched(id) { if (!Pomodoro.holding) root.release("switch") } }
    Connections { target: Focus; function onStateChangedTo(kind, label) { if (kind !== "focus" && !Pomodoro.holding) root.release("break") } }
    Connections {
        target: Pomodoro
        function onHoldingChanged() { if (!Pomodoro.holding) root.release("break") }
        function onEnded(phase) {   // urgent: it must reach the owner even while they work
            const rest = Math.round(Pomodoro.state.left / 60000) + " minutes"
            root.system("quest", "Pomodoro", phase === "focus" ? "Time for a break" : "Ready for the next round?",
                phase === "focus" ? rest + ". Rounds done today: " + Pomodoro.state.done : rest + " of focus", true, { panel: "shape" })
        }
    }

    // Crew, quests and disk warnings arrive as notifications in the chosen style.
    Connections {
        target: Orca
        function onAgentEvent(m, state) {
            root.lastAgent = Date.now()
            const key = state === "needs" ? "agentNeeds" : "agentDone"
            root.system("agent", m.agent, V.line(key, root.tone, { agent: m.agent }) || (m.agent + " " + state), m.project + " · " + m.title, state === "needs", { agent: m.handle })
        }
    }
    Connections {
        target: Hunter
        function onNews(e) {
            const n = (e.titles || []).length, title = n > 1 ? n + " quests" : n ? e.titles[0] : ""
            const words = e.kind === "finished" ? V.line("questDone", root.tone, { title: title }) || "Quest complete: " + title
                : e.kind === "level" ? (V.line("levelUp", root.tone, { level: e.level }) || "Level " + e.level) : H.words(e)
            root.system("quest", "Hunter", words, e.kind === "level" ? "Rank " + e.rank : n > 1 ? e.titles.join("\n") : "", false, { panel: "hunter" })
        }
    }
    Connections {
        target: Storage
        function onLevelCrossed(level, disk) {
            const pct = Math.round(disk.pct * 100)
            root.ingest({ appName: "Storehouse", summary: V.line(level === "crit" ? "diskCrit" : "diskWarn", root.tone, { pct: pct }) || ("Disk " + pct + "% full"),
                          body: disk.mount + "\nClick to see what fills it.", urgency: level === "crit" ? 2 : 1, go: { panel: "storehouse" } })
        }
    }

    // For the cockpit tools (tools/cockpit-mcp): read recent notifications, post a HUD message.
    IpcHandler {
        target: "notifs"
        function recent(n: int): string {
            return JSON.stringify(root.history.slice(0, Math.max(1, Math.min(n, 50))).map(i => ({ t: i.t, kind: i.kind, appName: i.appName, summary: i.summary, body: i.body })))
        }
        function post(app: string, summary: string, body: string): string {
            root.ingest({ appName: app, summary: summary, body: body, urgency: 1, hints: { "x-os-rise-kind": "agent" } })
            return "ok"
        }
    }
}
