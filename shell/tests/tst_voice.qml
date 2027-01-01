import QtQuick
import QtTest
import "../services/voice/voice.js" as V

TestCase {
    name: "voice"
    function test_voice_tones() {
        verify(V.line("agentDone", "sarcastic", { agent: "claude" }).indexOf("claude") !== -1)
        compare(V.line("agentDone", "plain", { agent: "claude" }), "claude finished.")
        compare(V.line("agentDone", "off", {}), "")
        compare(V.line("nope", "plain", {}), "")
        V.KEYS.forEach(k => { verify(V.line(k, "plain", {}).length > 0, k); verify(V.line(k, "sarcastic", {}).length > 0, k) })
    }
}
