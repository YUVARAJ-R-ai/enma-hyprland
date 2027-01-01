import QtQuick
import QtTest
import "../services/quick/quick.js" as Q
import "../services/notifs/notifs.js" as N

TestCase {
    name: "quick"
    function test_loadout_from_options() {
        const o = { lecture_wifi: false, lecture_dnd: true, lecture_audio: "buds", lecture_agents: "quiet" }
        const l = Q.loadout(o, "lecture")
        compare(l, { name: "lecture", wifi: false, dnd: true, audio: "buds", agents: "quiet" })
        compare(Q.loadout({}, "forge").agents, "normal")   // manifest-less fallback = built-in default
    }
    function test_wifi_list_parse() {
        const t = "*:Home\\:5G:80:WPA2\n:Cafe:40:\n:Home\\:5G:60:WPA2\n:--:10:\n::30:WPA2\n:Lab:90:WPA3\n"
        compare(Q.wifi(t), [
            { ssid: "Home:5G", signal: 80, secure: true, login: false, active: true },
            { ssid: "Lab", signal: 90, secure: true, login: false, active: false },
            { ssid: "Cafe", signal: 40, secure: false, login: false, active: false }])
    }
    function test_wifi_with_a_user_name() { verify(Q.wifi(":Campus:70:WPA2 802.1X\n")[0].login) }
    function test_saved_networks() {
        compare(Q.saved("Home\\:5G:802-11-wireless\nCable:802-3-ethernet\n"), ["Home:5G"])
    }
    function test_wifi_errors_in_words() {
        compare(Q.wifiError("", 0), "")
        verify(Q.wifiError("Warning: password for '802-11-wireless-security.psk' not given in 'passwd-file' and nmcli cannot ask without '--ask' option.\nError: Connection activation failed: Secrets were required, but not provided.", 4).password)
        verify(!Q.wifiError("Error: No network with SSID 'x' found.", 10).password)
        compare(Q.wifiError("Error: No network with SSID 'x' found.", 10).text, "No network with SSID 'x' found.")
        verify(Q.wifiError("", 4).text)
    }
    function test_brightness_parse() {
        compare(Q.brightness("intel_backlight,backlight,40000,42%,96000\n"), 0.42)
        compare(Q.brightness("garbage"), null)
    }
    function test_agent_modes_route() {
        const st = N.DEFAULT_STYLES, agent = { kind: "agent", urgent: false }
        compare(N.route(agent, st, { focused: false, dnd: false, agentMode: "quiet" }), { style: "whisper", hold: false })
        compare(N.route(agent, st, { focused: false, dnd: false, agentMode: "held" }), { style: "raven", hold: true })
        compare(N.route({ kind: "agent", urgent: true }, st, { focused: false, dnd: false, agentMode: "held" }), { style: "raven", hold: false })
    }
}
