pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services.library
import qs.services.media
import "../../services/library/library.js" as L
import "../../services/web/web.js" as W
import "icons.js" as I

// Everything that plays: the places at the left, their list in the middle, the player at the right.
Item {
    id: page
    required property var menu           // the MenuView: naming its type here would be a circle
    readonly property string source: menu.source
    readonly property var sources: [["now", "Playing now", I.now], ["spotify", "Spotify", W.PLACES.spotify.icon], ["youtube", "YouTube", W.PLACES.youtube.icon], ["videos", "Videos", I.video]]
    function played(song) { return { kind: "song", title: song.title, sub: [song.artist, song.app].filter(Boolean).join(", "), art: song.art, url: song.url, app: song.app } }
    readonly property var rows: source === "now" ? Media.players.map(p => ({ kind: "player", title: p.trackTitle || p.identity, sub: [p.trackArtist, p.identity].filter(Boolean).join(", "), art: p.trackArtUrl || "", id: p.dbusName, on: p === Media.player, tail: p.isPlaying ? "Playing" : "Paused" })).concat(Media.recent.filter(s => !Media.players.some(p => p.trackTitle === s.title)).map(played))
        : source === "spotify" ? Media.recent.filter(s => L.from(s.app) === "spotify").map(played)
        : source === "youtube" ? Library.answers : Library.videos
    readonly property string empty: ({
        now: "Nothing has played yet. What you play in Spotify, YouTube or a video shows here.",
        spotify: "Songs you play in Spotify collect here, ready to play again.",
        youtube: Library.searching ? "Asking YouTube…" : Library.trouble || (Library.asked ? "YouTube found nothing for “" + Library.asked + "”." : "Type above what you want to watch and press Enter."),
        videos: Library.scanning ? "Looking through your folders…" : Library.folders.length ? "No videos in " + Library.folders.join(", ") + "." : "Choose your video folders in Settings, Music and video."
    })[source]
    function open(row) {
        if (row.kind === "player") Media.chosen = row.id
        else { Library.play(row); page.menu.dismiss() }
    }
    function look() { if (menu.active && source === "videos") Library.scan() }
    onSourceChanged: look()
    Component.onCompleted: look()
    Connections { target: page.menu; function onActiveChanged() { page.look() } }

    Card {   // places
        width: 56; height: 396; pad: 6
        Column {
            spacing: 6
            Repeater { model: page.sources; IconBtn { required property var modelData; size: 44; icon: modelData[2]; name: modelData[1]; on: page.source === modelData[0]; onClicked: page.menu.source = modelData[0] } }
        }
    }
    Card {
        x: 68; width: 520; height: 396; pad: 10
        Words { x: 8; y: 7; text: page.sources.find(s => s[0] === page.source)[1]; font.pixelSize: 19; heavy: 600 }
        Btn {
            anchors.right: parent.right; height: 36; size: 15
            visible: page.source !== "now" || Media.recent.length > 0
            text: ({ now: "Forget the list", spotify: "Open Spotify", youtube: "Open YouTube", videos: "Folders" })[page.source]
            onClicked: page.source === "now" ? Media.forget() : page.source === "videos" ? Bus.send("menu", "open", "music") : page.menu.act({ kind: "web", id: page.source, label: text.slice(5), q: "" })
        }
        ListView {
            id: list
            anchors { fill: parent; topMargin: 46 }
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: page.rows
            delegate: Entry {
                required property var modelData
                width: list.width
                height: page.source === "youtube" ? 64 : 56
                plateW: page.source === "youtube" ? 90 : 40; plate: page.source === "youtube" ? 50 : 40
                title: modelData.title; sub: modelData.sub || ""; art: modelData.art || ""; tail: modelData.tail || ""
                icon: modelData.kind === "video" ? I.video : I.media
                on: modelData.on === true
                onClicked: page.open(modelData)
            }
        }
        Words { visible: !page.rows.length; anchors.centerIn: parent; width: 360; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: page.empty; font.pixelSize: 16; opacity: .8 }
    }
    Card {   // the player
        id: deck
        x: 600; width: 256; height: 396
        readonly property var it: Media.present ? { title: Media.title, artist: Media.artist, art: Media.art } : Media.last
        Rectangle {
            id: cover
            width: parent.width; height: 158
            radius: Math.min(14, Theme.radius)
            color: Qt.alpha(Theme.paper, .1)
            clip: true
            LineIcon { anchors.centerIn: parent; size: 54; path: I.media; color: Theme.paper; opacity: .6 }
            Image { anchors.fill: parent; source: deck.it.art || ""; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize { width: 512; height: 512 } }
            IconBtn { anchors { right: parent.right; top: parent.top; margins: 6 } size: 34; main: true; icon: I.full; name: "Music on the whole screen"; onClicked: page.menu.act({ kind: "panel", target: "music", action: "toggle" }) }
        }
        Words { id: name; y: 168; width: parent.width; elide: Text.ElideRight; text: deck.it.title || "Nothing playing"; font.pixelSize: 17; heavy: 600 }
        Words { y: 191; width: parent.width; elide: Text.ElideRight; text: Media.present ? [Media.artist, Media.app].filter(Boolean).join(", ") : deck.it.title ? "Played last" : ""; font.pixelSize: 14; opacity: .8 }
        SeekLine { y: 220; width: parent.width; enabled: Media.canSeek; value: Media.present ? page.menu.songAt : 0; onSought: v => { Media.seek(v); page.menu.songAt = v } }
        Words { y: 238; text: L.time(Media.length * page.menu.songAt); font.pixelSize: 14; opacity: .8 }
        Words { y: 238; anchors.right: parent.right; text: L.time(Media.length); font.pixelSize: 14; opacity: .8 }
        Row {
            y: 266; anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            IconBtn { anchors.verticalCenter: parent.verticalCenter; size: 36; enabled: Media.canShuffle; on: Media.shuffled; icon: I.shuffle; name: "Shuffle"; onClicked: Media.shuffle() }
            IconBtn { anchors.verticalCenter: parent.verticalCenter; enabled: Media.present; icon: I.previous; name: "Previous"; onClicked: Media.previous() }
            IconBtn { size: 52; main: true; enabled: Media.present; icon: Media.playing ? I.pause : I.play; name: Media.playing ? "Pause" : "Play"; onClicked: Media.toggle() }
            IconBtn { anchors.verticalCenter: parent.verticalCenter; enabled: Media.present; icon: I.next; name: "Next"; onClicked: Media.next() }
            IconBtn { anchors.verticalCenter: parent.verticalCenter; size: 36; enabled: Media.canRepeat; on: Media.repeats > 0; icon: I.repeat; name: ["Repeat is off", "Repeat all", "Repeat this one"][Media.repeats]; onClicked: Media.repeat() }
        }
        Level { anchors.bottom: parent.bottom; width: parent.width; labelWidth: 56; visible: page.menu.hasSound; name: "Volume"; value: page.menu.sound; onMoved: v => page.menu.setSound(v) }
    }
}
