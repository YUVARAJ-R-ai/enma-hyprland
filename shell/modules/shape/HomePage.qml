pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.core
import qs.services.audio
import qs.services.media
import qs.services.pomodoro
import "icons.js" as I
import "shape.js" as S

// First page: the time and today's quest, the month, and what is running (music, Pomodoro, light and sound).
Item {
    id: page
    required property var menu           // the MenuView: naming its type here would be a circle
    readonly property var opts: menu.opts
    property int ahead: 0                // months from now
    readonly property bool h24: ((Settings.module("bar") || {}).options || {}).clock24h === true
    readonly property date first: new Date(clock.date.getFullYear(), clock.date.getMonth() + ahead, 1)
    Connections { target: page.menu; function onActiveChanged() { page.ahead = 0 } }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Card {   // the time
        id: time
        width: 232; height: 252
        Item {
            visible: page.opts.clock !== "digits"
            anchors.horizontalCenter: parent.horizontalCenter
            width: 168; height: 168
            Repeater {
                model: 12
                Item {
                    id: tick
                    required property int index
                    anchors.fill: parent
                    rotation: index * 30
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: tick.index % 3 ? 2 : 4; height: tick.index % 3 ? 8 : 14; radius: 1; color: Theme.paper; opacity: tick.index % 3 ? .5 : .9 }
                }
            }
            Item { anchors.fill: parent; rotation: (clock.hours % 12) * 30 + clock.minutes / 2; Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 40; width: 7; height: 52; radius: 3.5; color: Theme.paper } }
            Item { anchors.fill: parent; rotation: clock.minutes * 6; Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 20; width: 4; height: 74; radius: 2; color: Theme.hot } }
            Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: Theme.hot }
        }
        Text {
            visible: page.opts.clock === "digits"
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 44 }
            text: Qt.formatTime(clock.date, page.h24 ? "HH:mm" : "h:mm AP").split(" ")[0]
            font { family: Theme.fontTitle; pixelSize: 66 }
            color: Theme.paper
        }
        Column {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            Words { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(clock.date, "dddd"); font.pixelSize: 19; heavy: 600 }
            Words { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(clock.date, "d MMMM") + (page.opts.clock === "digits" ? "" : ", " + Qt.formatTime(clock.date, page.h24 ? "HH:mm" : "h:mm AP")); font.pixelSize: 15; opacity: .8 }
        }
    }
    Card {   // today's one thing
        y: 264; width: 232; height: 132
        title: page.menu.quest ? "Today's quest" : "Today"
        Words { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: page.menu.quest ? page.menu.quest.title : "No quest is waiting"; font.pixelSize: 16; heavy: 600 }
        Btn {
            anchors.bottom: parent.bottom
            visible: page.menu.quest === null || !page.menu.questStarted || page.menu.questReportable
            height: 36
            text: !page.menu.quest ? "Open quests" : page.menu.questStarted ? "Done" : "Start"
            onClicked: !page.menu.quest ? page.menu.act({ kind: "panel", target: "hunter", action: "toggle" }) : page.menu.questStarted ? page.menu.questDone() : page.menu.questStart()
        }
    }

    Card {   // the month
        id: month
        x: 244; width: 344; height: 396
        readonly property real cell: width - 2 * pad
        Words { anchors.verticalCenter: back.verticalCenter; x: 8; text: Qt.formatDate(page.first, "MMMM yyyy"); font.pixelSize: 19; heavy: 600; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.ahead = 0 } }
        IconBtn { id: back; anchors { right: fwd.left; rightMargin: 4 } size: 36; icon: I.back; name: "Month before"; onClicked: page.ahead-- }
        IconBtn { id: fwd; anchors.right: parent.right; size: 36; icon: I.forward; name: "Month after"; onClicked: page.ahead++ }
        Grid {
            id: days
            y: 46
            columns: 7
            readonly property real w: month.cell / 7
            Repeater {
                model: S.weekdays(page.opts.week !== "sunday")
                Words { required property string modelData; width: days.w; height: 28; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: 14; opacity: .7 }
            }
            Repeater {
                model: S.month(page.first, clock.date, page.opts.week !== "sunday")
                Item {
                    id: day
                    required property var modelData
                    width: days.w; height: 48
                    Rectangle { anchors.centerIn: parent; width: 38; height: 38; radius: Math.min(19, Theme.radius); visible: day.modelData.today; color: Theme.hot }
                    Words { anchors.centerIn: parent; text: day.modelData.day; font.pixelSize: 16; heavy: day.modelData.today ? 700 : 500; opacity: day.modelData.inside ? 1 : .3; color: day.modelData.today ? Theme.hotFg : Theme.paper }
                }
            }
        }
    }

    Card {   // what plays, or played last
        id: song
        x: 600; width: 256; height: 164
        readonly property var it: Media.present ? { title: Media.title, artist: Media.artist, art: Media.art } : Media.last
        Entry {
            x: -8; y: -6; width: parent.width + 16; height: 62; plate: 50
            title: song.it.title || "Nothing played yet"
            sub: Media.present ? song.it.artist || Media.app : song.it.title ? "Played last" : "Spotify, YouTube or a video"
            art: song.it.art || ""; icon: I.media
            onClicked: page.menu.go("media")
        }
        SeekLine { y: 62; width: parent.width; visible: Media.length > 0; value: page.menu.songAt; onSought: v => { Media.seek(v); page.menu.songAt = v } }
        Row {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            spacing: 14
            visible: Media.present
            IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: I.previous; name: "Previous"; onClicked: Media.previous() }
            IconBtn { size: 48; main: true; icon: Media.playing ? I.pause : I.play; name: Media.playing ? "Pause" : "Play"; onClicked: Media.toggle() }
            IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: I.next; name: "Next"; onClicked: Media.next() }
        }
        Btn { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } visible: !Media.present; text: "Play something"; onClicked: page.menu.go("media") }
    }
    Card {   // Pomodoro
        x: 600; y: 176; width: 256; height: 134
        title: Pomodoro.on ? Pomodoro.name + ", round " + Pomodoro.state.round + " of " + Pomodoro.conf.rounds : "Pomodoro" + (Pomodoro.state.done ? ", " + Pomodoro.state.done + " done today" : "")
        Words { y: -4; text: Pomodoro.on ? Pomodoro.clock : Pomodoro.conf.focus + " min"; font.pixelSize: 24; heavy: 600 }
        Row {
            anchors { bottom: parent.bottom; left: parent.left }
            spacing: 6
            Btn { height: 34; size: 15; text: Pomodoro.running ? "Pause" : "Start"; onClicked: Pomodoro.toggle() }
            Btn { height: 34; size: 15; visible: Pomodoro.on; text: "Skip"; onClicked: Pomodoro.skip() }
            Btn { height: 34; size: 15; visible: Pomodoro.on; text: "Stop"; onClicked: Pomodoro.stop() }
            Btn { height: 34; size: 15; visible: !Pomodoro.on; text: "Study"; Accessible.name: "Study: open Obsidian and start a round"; onClicked: page.menu.act({ kind: "web", id: "study", label: "Study", q: "" }) }
        }
    }
    Card {   // light and sound
        visible: page.menu.light >= 0 || page.menu.hasSound
        x: 600; y: 322; width: 256; height: 74
        pad: 11
        Column {
            width: parent.width
            Level { width: parent.width; labelWidth: 78; visible: page.menu.light >= 0; name: "Brightness"; value: page.menu.light; onMoved: v => page.menu.setLight(v) }
            Level { width: parent.width; labelWidth: 78; visible: page.menu.hasSound; name: pick ? Audio.where : "Volume"; pick: Audio.outputs.length > 1; value: page.menu.sound; onMoved: v => page.menu.setSound(v); onPicked: if (!page.menu.dryRun) Audio.next() }
        }
    }
}
