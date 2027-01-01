import QtQuick
import QtTest
import "../services/screens/screens.js" as S
import "../services/audio/audio.js" as A

TestCase {
    name: "screens and sound"
    readonly property var lap: ({ id: 0, name: "eDP-1", make: "Chimei", model: "0x1618", serial: "", width: 1920, height: 1200, refreshRate: 60.001, scale: 1, disabled: false, mirrorOf: "none" })
    readonly property var pro: ({ id: 1, name: "HDMI-A-1", make: "Epson", model: "EB-X41", serial: "7", width: 1024, height: 768, refreshRate: 60, scale: 1, disabled: false, mirrorOf: "none", availableModes: ["1024x768@60.00Hz", "1920x1080@50.00Hz", "1920x1080@60.00Hz", "junk"] })
    function w(o, x) { return Object.assign({}, o, x) }

    function test_which_is_which() {
        compare(S.own([pro, lap]).name, "eDP-1"); compare(S.other([pro, lap]).name, "HDMI-A-1"); compare(S.other([lap]), null)
        compare(S.title(pro), "Epson EB-X41"); compare(S.title(lap), "Laptop screen")
        compare(S.sizes(pro), ["1920x1080@60.00", "1024x768@60.00"])
    }
    function test_modes_go_there_and_back() {
        const l = [lap, pro]
        compare(S.mode(l), "extend"); compare(S.mode([lap]), "")
        compare(S.mode([lap, w(pro, { mirrorOf: "0" })]), "duplicate")
        compare(S.mode([lap, w(pro, { disabled: true })]), "laptop"); compare(S.mode([w(lap, { disabled: true }), pro]), "projector")
        compare(S.lines(l, "duplicate"), ["eDP-1,1920x1200@60.00,0x0,1", "HDMI-A-1,preferred,auto,1,mirror,eDP-1"])
        compare(S.lines(l, "extend", { other: { side: "left", scale: 1.25 } })[1], "HDMI-A-1,preferred,auto-left,1.25")
        compare(S.lines(l, "projector"), ["HDMI-A-1,preferred,0x0,1", "eDP-1,disable"])   // never dark on both
        compare(S.lines(l, "laptop")[1], "HDMI-A-1,disable")
        compare(S.lines([lap, w(pro, { availableModes: ["3840x2160@30.00Hz"] })], "extend")[1], "HDMI-A-1,preferred,auto-right,2")
    }
    function test_unplugged_lights_the_laptop() {
        compare(S.unplugged([w(lap, { disabled: true })], "HDMI-A-1"), ["eDP-1,1920x1200@60.00,0x0,1", "HDMI-A-1,preferred,auto,1"])
        compare(S.unplugged([lap], "HDMI-A-1"), ["HDMI-A-1,preferred,auto,1"])
    }
    function test_nothing_strange_reaches_the_command() {
        compare(S.read(JSON.stringify([w(pro, { name: "X ; dispatch exit" }), lap])).length, 1); compare(S.read("oops"), null)
        const l = S.lines([lap, pro], "extend", { own: { size: "1x1 ; dispatch exit", scale: "9 ; x" }, other: { side: "; x", size: ";" } }).join()
        verify(l.indexOf(";") < 0, l)
    }
    function test_sound_that_is_switched_off() {
        const card = (active, routes) => ({ id: 50, info: { props: { "media.class": "Audio/Device", "device.description": "Ryzen HD Audio Controller" }, params: { Profile: [{ index: 2, name: active }],
            EnumProfile: [{ index: 0, name: "off", available: "yes" }, { index: 1, name: "output:analog-stereo+input:analog-stereo", available: "yes" }, { index: 2, name: "output:analog-stereo", available: "yes" }, { index: 3, name: "input:analog-stereo", available: "yes" }], EnumRoute: routes } } })
        const mic = { direction: "Input", description: "Internal Microphone", available: "unknown" }
        compare(A.asleep(JSON.stringify([card("output:analog-stereo", [mic])])), [{ device: 50, profile: 1, input: true, label: "Internal Microphone", card: "Ryzen HD Audio" }])   // the speakers stay on
        compare(A.asleep(JSON.stringify([card("output:analog-stereo+input:analog-stereo", [mic])])), [])
        compare(A.asleep(JSON.stringify([card("output:analog-stereo", [w(mic, { available: "no" })])])), [])
        compare(A.asleep("oops"), [])
        compare(A.name({ description: "AB13X Headset Adapter Analog Stereo" }), "AB13X Headset Adapter")
    }
}
