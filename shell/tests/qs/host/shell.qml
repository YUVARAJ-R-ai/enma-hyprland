import QtQuick
import Quickshell
import "./core"
import "./lib"

ShellRoot {
    QsTest { id: t }
    CoreIpc { id: ipc }
    Variants {
        model: Registry.manifests.map(m => m.id)
        ModuleHost { required property var modelData; moduleId: modelData }
    }
    function st(id) { return Registry.status[id] || { state: "missing", error: "" } }
    Timer {
        interval: 300; running: true
        onTriggered: {
            t.check("tst_host_single_load", Registry.hosts.good.loads === 1 && Registry.hosts.broken.loads === 1, "good=" + Registry.hosts.good.loads + " broken=" + Registry.hosts.broken.loads)
            t.check("tst_host_loads_good", st("good").state === "ready", JSON.stringify(st("good")))
            t.check("tst_host_failed_module", st("broken").state === "failed" && st("broken").error.length > 0, JSON.stringify(st("broken")))
            t.check("tst_host_others_survive", st("good").state === "ready")
            // A module must share the shell's core singletons, not load its own copies (seen in the first nested run).
            const inst = Registry.hosts.good.instance
            t.check("tst_host_module_shares_registry", inst && inst.registry === Registry, "module sees " + (inst ? Object.keys(inst.registry.status).length : -1) + " modules")
            t.check("tst_host_module_shares_settings", inst && inst.settings === Settings)
            t.check("tst_host_disabled", st("off").state === "off", JSON.stringify(st("off")))
            t.check("tst_host_disabled_never_loaded", Registry.hosts.off.loads === 0, "off loads=" + Registry.hosts.off.loads)
            t.check("tst_host_bad_manifest", st("badmanifest").state === "failed" && st("badmanifest").error.indexOf("variants") !== -1, JSON.stringify(st("badmanifest")))
            const listed = JSON.parse(ipc.modules())
            t.check("tst_ipc_modules_json", listed.good.state === "ready" && listed.broken.state === "failed", ipc.modules())
            ipc.disable("good")
            t.check("tst_ipc_disable", st("good").state === "off", JSON.stringify(st("good")))
            ipc.enable("good")
            t.check("tst_ipc_enable", st("good").state === "ready", JSON.stringify(st("good")))
            t.check("tst_ipc_reload", ipc.reload("good").indexOf("ready") !== -1 && st("good").state === "ready")
            t.check("tst_ipc_unknown", ipc.disable("zzz").indexOf("unknown") !== -1)
            ipc.safe(true)
            t.check("tst_ipc_safe_mode", st("good").state === "off" && Settings.safeMode, JSON.stringify(st("good")))
            ipc.safe(false)
            t.check("tst_ipc_safe_off", st("good").state === "ready", JSON.stringify(st("good")))
            t.check("tst_theme_fixed", Theme.you.toString() === "#c8321f" && Theme.agent.toString() === "#4cc3ff", Theme.you)
            t.done()
        }
    }
}
