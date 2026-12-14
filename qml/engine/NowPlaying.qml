import QtQuick

// "What is playing", as players see it. In the editor/gallery, with no music on, it shows sample data.
QtObject {
    id: now
    property bool demo: false
    property bool forceDemo: false
    property bool running: true

    readonly property bool live: Media.available && Media.title !== ""
    readonly property bool useDemo: forceDemo || (demo && !live)

    property real demoPos: 47000
    property bool demoPlaying: true
    property bool demoShuffle: false
    property string demoLoop: "None"
    readonly property int demoLength: 184000

    readonly property string title: useDemo ? qsTr("Late-night lofi to code to") : (Media.title || qsTr("Nothing playing"))
    readonly property string artist: useDemo ? qsTr("Kitten Records") : Media.artist
    readonly property string album: useDemo ? qsTr("Night Sessions") : Media.album
    readonly property string artUrl: useDemo ? "" : Media.artUrl
    readonly property real length: useDemo ? demoLength : Media.length
    readonly property real position: useDemo ? demoPos : Media.position
    readonly property bool playing: useDemo ? demoPlaying : Media.playing
    readonly property bool shuffle: useDemo ? demoShuffle : Media.shuffle
    readonly property string loopStatus: useDemo ? demoLoop : Media.loopStatus
    readonly property string playerName: useDemo ? qsTr("Sample") : Media.playerName
    readonly property real volume: Media.systemVolume
    readonly property bool muted: Media.systemMuted

    // Album-art palette, with a smooth transition when the song changes.
    property color main: useDemo ? "#ff8fc7" : Media.coverColor
    property color second: useDemo ? "#b07cff" : Media.coverColor2
    property color dark: useDemo ? "#1d1a2b" : Media.coverDark
    property color light: useDemo ? "#fff0f8" : Media.coverLight
    property color textColor: useDemo ? "#ffffff" : Media.coverText
    Behavior on main { ColorAnimation { duration: 700 } }
    Behavior on second { ColorAnimation { duration: 700 } }
    Behavior on dark { ColorAnimation { duration: 700 } }
    Behavior on light { ColorAnimation { duration: 700 } }
    Behavior on textColor { ColorAnimation { duration: 700 } }

    function color(token) {
        const m = /^auto:(\w+)(?:\/(\d+))?$/.exec(String(token));
        if (!m)
            return token;
        let c = m[1] === "second" ? second : m[1] === "dark" ? dark : m[1] === "light" ? light : m[1] === "text" ? textColor : main;
        if (m[2] !== undefined)
            c = Qt.rgba(c.r, c.g, c.b, c.a * Math.min(100, Number(m[2])) / 100);
        return c;
    }

    readonly property var locale: Qt.locale(Lang.language === "en" ? "en_US" : Lang.language)
    property date clock: new Date()
    property Timer clockTimer: Timer {
        interval: 1000
        repeat: true
        running: now.running
        onTriggered: now.clock = new Date()
    }

    property Timer demoClock: Timer {
        interval: 250
        repeat: true
        running: now.running && now.useDemo && now.demoPlaying
        onTriggered: now.demoPos = (now.demoPos + 250) % now.demoLength
    }

    function time(ms) {
        if (!(ms > 0))
            return "0:00";
        const s = Math.floor(ms / 1000);
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(sec).padStart(2, "0");
    }

    function format(tpl) {
        return String(tpl).replace(/\{(\w+)\}/g, (m, k) => {
            switch (k) {
            case "title": return now.title;
            case "artist": return now.artist;
            case "album": return now.album;
            case "position": return now.time(now.position);
            case "duration": return now.time(now.length);
            case "remaining": return "-" + now.time(now.length - now.position);
            case "player": return now.playerName;
            case "status": return now.playing ? qsTr("Playing") : qsTr("Paused");
            case "time": return now.clock.toLocaleTimeString(now.locale, Locale.ShortFormat);
            case "date": return now.clock.toLocaleDateString(now.locale, now.locale.name.startsWith("en") ? "MMM d" : "d MMM");
            case "volume": return Math.round(now.volume * 100) + "%";
            default: return m;
            }
        });
    }

    function seek(ms) {
        if (useDemo) demoPos = Math.max(0, Math.min(demoLength, ms)); else Media.seek(ms);
    }

    signal galleryRequested()
    signal hideRequested()
    signal collapseRequested()

    function act(action) {
        switch (action) {
        case "volup": Media.changeSystemVolume(0.05); return;
        case "voldown": Media.changeSystemVolume(-0.05); return;
        case "mute": Media.toggleMute(); return;
        case "gallery": galleryRequested(); return;
        case "hide": hideRequested(); return;
        case "collapse": collapseRequested(); return;
        }
        if (useDemo) {
            if (action === "playpause") demoPlaying = !demoPlaying;
            else if (action === "shuffle") demoShuffle = !demoShuffle;
            else if (action === "repeat") demoLoop = demoLoop === "None" ? "Playlist" : demoLoop === "Playlist" ? "Track" : "None";
            else if (action === "next" || action === "previous") demoPos = 0;
            else if (action === "seekback") seek(demoPos - 10000);
            else if (action === "seekfwd") seek(demoPos + 10000);
            return;
        }
        switch (action) {
        case "playpause": Media.playPause(); break;
        case "next": Media.next(); break;
        case "previous": Media.previous(); break;
        case "seekback": Media.seekBy(-10000); break;
        case "seekfwd": Media.seekBy(10000); break;
        case "shuffle": Media.toggleShuffle(); break;
        case "repeat": Media.cycleLoop(); break;
        case "open": Media.raise(); break;
        }
    }
}
