import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"
import "./services/light"
import "./services/notifs"
import "./modules/quick"

// Loadouts apply in one press (commands captured, never run); Wi-Fi list cached then rescanned;
// brightness read; restart needs a second press.
ShellRoot {
    QsTest { id: t }
    property var cmds: []
    QuickContent { id: q; width: 440; height: 600; dryRun: true; onRan: cmd => cmds.push(cmd.join(" ")) }
    property int step: 0
    FileView { id: calls; path: Quickshell.shellDir + "/nmcli-calls"; blockLoading: true; printErrors: false }
    FileView { id: sets; path: Quickshell.shellDir + "/light-calls"; blockLoading: true; printErrors: false }
    function nmcli() { calls.reload(); calls.waitForJob(); return calls.text() }
    Timer {
        id: tick; interval: 100; running: true; repeat: true
        onTriggered: {
            step++
            if (step === 2) {
                q.apply("lecture")
                t.check("tst_quick_loadout_commands", cmds.some(c => / radio wifi off$/.test(c)), cmds.join(" | "))
                t.check("tst_quick_loadout_inprocess", Notifs.dnd && Notifs.agentMode === "quiet" && q.current === "lecture")
                q.apply("leisure")
                t.check("tst_quick_leisure", !Notifs.dnd && q.current === "leisure")
                q.refresh()
                t.check("tst_quick_restart_confirms", q.power("reboot") === "confirm" && cmds.indexOf("systemctl reboot") === -1)
                t.check("tst_quick_restart_second_press", q.power("reboot") === "done" && cmds.indexOf("systemctl reboot") !== -1)
            } else if (step === 10) {
                t.check("tst_quick_wifi_list", q.networks.length === 3 && q.networks[0].ssid === "Home" && q.networks[0].active, JSON.stringify(q.networks))
                t.check("tst_quick_brightness_read", Math.abs(q.light - 0.42) < 0.001, q.light)
                Light.set(0); Light.set(.3); Light.set(0)
                t.check("tst_light_never_black", Light.value === .05, Light.value)
                q.pick(q.networks.find(n => n.ssid === "Lab"))
                t.check("tst_wifi_new_locked_network_asks", q.asking === "Lab" && nmcli().indexOf("wifi connect") === -1, q.asking)
                q.passwordField.text = "half"
                q.networks = q.networks.slice()            // a scan came in
                t.check("tst_wifi_scan_keeps_what_is_typed", q.passwordField.text === "half" && q.asking === "Lab", q.passwordField.text)
                q.connectWifi("Lab", "wrong one")
            } else if (step === 16) {
                sets.reload(); sets.waitForJob()
                t.check("tst_light_last_value_wins_one_at_a_time", /^set [0-9]+%\nset 5%\n$|^set 5%\n$/.test(sets.text()), sets.text())
                t.check("tst_wifi_wrong_password_is_said", q.asking === "Lab" && q.wifiNote !== "" && q.joining === "", q.wifiNote)
                q.connectWifi("Lab", "it's right $x")
            } else if (step === 22) {
                t.check("tst_wifi_right_password", q.asking === "" && q.wifiNote === "Connected to Lab.", q.wifiNote)
                t.check("tst_wifi_password_not_on_a_command_line", nmcli().indexOf("connect Lab") !== -1 && nmcli().indexOf("right") === -1, nmcli())
                q.pick({ ssid: "Home", secure: true, login: false, active: false })     // saved: no question
                t.check("tst_wifi_saved_network_just_connects", q.asking === "" && q.joining === "Home", q.joining)
            } else if (step === 28) {
                t.check("tst_wifi_saved_connected", q.wifiNote === "Connected to Home.", q.wifiNote)
                q.pick({ ssid: "Gone", secure: false, login: false, active: false })
            } else if (step === 34) {
                t.check("tst_wifi_error_is_shown", q.wifiNote.indexOf("No network") === 0 && q.asking === "", q.wifiNote)
                q.pick({ ssid: "Campus", secure: true, login: true, active: false })
                t.check("tst_wifi_user_name_network_opens_the_editor", q.asking === "" && cmds.some(c => c.indexOf("nm-connection-editor") === 0) && q.wifiNote !== "", q.wifiNote)
                tick.running = false
                t.done()
            }
        }
    }
}
