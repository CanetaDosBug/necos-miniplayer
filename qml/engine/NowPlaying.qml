import QtQuick

// "What is playing", as players see it. In the editor/gallery, with no music on, it shows sample data.
QtObject {
    id: now
    property bool demo: false
    property bool forceDemo: false
    property bool running: true
    // "Reduce motion" (Settings): elements skip what only moves for show (text transitions,
    // smooth lyric scrolling); what they mean stays.
    property bool reduceMotion: false

    readonly property bool live: Media.available && Media.title !== ""
    readonly property bool useDemo: forceDemo || (demo && !live)

    property real demoPos: 47000
    property bool demoPlaying: true
    property bool demoShuffle: false
    property string demoLoop: "None"
    readonly property int demoLength: 184000

    // Sample songs: "next" and "previous" move between them, so song changes can be tried out.
    property int demoTrack: 0
    readonly property var demoTracks: [
        [qsTr("Late-night lofi to code to"), qsTr("Kitten Records"), qsTr("Night Sessions")],
        [qsTr("Strawberry Skies"), qsTr("Mochi Pop"), qsTr("Sweet Tooth")],
        [qsTr("Neon Rain"), qsTr("Midnight Arcade"), qsTr("City Lights")]
    ]
    readonly property var demoSong: demoTracks[((demoTrack % demoTracks.length) + demoTracks.length) % demoTracks.length]
    // --render can show the sample song in other words, with another cover (or none: ""), at
    // another volume and stopped at one moment, to see how a player takes them.
    property var demoSays: ({})
    property real demoVolume: -1
    property bool demoHeld: false
    readonly property string title: useDemo ? (demoSays.title ?? demoSong[0]) : (Media.title || qsTr("Nothing playing"))
    readonly property string artist: useDemo ? (demoSays.artist ?? demoSong[1]) : Media.artist
    readonly property string album: useDemo ? (demoSays.album ?? demoSong[2]) : Media.album
    readonly property string artUrl: useDemo ? (demoSays.art ?? "") : Media.artUrl
    readonly property var demoColors: useDemo && demoSays.art !== undefined ? Media.colorsOf(demoSays.art)
        : { main: "#ff8fc7", second: "#b07cff", dark: "#1d1a2b", light: "#fff0f8", text: "#ffffff" }
    readonly property real length: useDemo ? demoLength : Media.length
    readonly property real position: useDemo ? demoPos : Media.position
    readonly property bool playing: useDemo ? demoPlaying : Media.playing
    readonly property real rate: useDemo ? 1 : Media.rate
    readonly property bool shuffle: useDemo ? demoShuffle : Media.shuffle
    readonly property string loopStatus: useDemo ? demoLoop : Media.loopStatus
    // Browsers don't take shuffle and repeat from other programs: only through the extension.
    readonly property bool canShuffle: useDemo || Media.canShuffle
    readonly property bool canLoop: useDemo || Media.canLoop
    readonly property bool needsExtension: !useDemo && Media.needsExtension
    readonly property string playerName: useDemo ? qsTr("Sample") : Media.playerName
    readonly property real volume: useDemo && demoVolume >= 0 ? demoVolume : Media.systemVolume
    readonly property bool muted: useDemo && demoVolume >= 0 ? false : Media.systemMuted
    // Just the music app (falls back to the system volume when its stream can't be found).
    readonly property bool appVolumeAvailable: Media.appVolumeAvailable
    readonly property real appVolume: useDemo && demoVolume >= 0 ? demoVolume : Media.appVolumeAvailable ? Media.appVolume : Media.systemVolume
    readonly property bool appMuted: useDemo && demoVolume >= 0 ? false : Media.appVolumeAvailable ? Media.appMuted : Media.systemMuted
    // While someone drags a progress bar: how far along the song their hand is (0..1; -1 = nobody
    // does). And whether they are moving the volume. What follows them goes with the hand.
    property real scrub: -1
    property bool volumeHeld: false
    property bool demoLiked: false
    readonly property bool liked: useDemo ? demoLiked : Media.liked
    // Bumps on every new song: elements use it to play their change transitions.
    property int trackSerial: 0
    // Sleep timer: minutes before the music pauses by itself (0 = off).
    property int demoSleep: 0
    readonly property int sleepMinutes: useDemo ? demoSleep : Media.sleepMinutes
    readonly property string trackKey: title + "\u001f" + artist
    onTrackKeyChanged: trackSerial++

    // Album-art palette, with a smooth transition when the song changes.
    property color main: useDemo ? demoColors.main : Media.coverColor
    property color second: useDemo ? demoColors.second : Media.coverColor2
    property color dark: useDemo ? demoColors.dark : Media.coverDark
    property color light: useDemo ? demoColors.light : Media.coverLight
    property color textColor: useDemo ? demoColors.text : Media.coverText
    Behavior on main { ColorAnimation { duration: 700 } }
    Behavior on second { ColorAnimation { duration: 700 } }
    Behavior on dark { ColorAnimation { duration: 700 } }
    Behavior on light { ColorAnimation { duration: 700 } }
    Behavior on textColor { ColorAnimation { duration: 700 } }

    // ---- album tint (the player's "Tint with album colors"): every colored color of the player
    // turns toward the album art's hue, keeping its lightness, saturation and transparency ----
    property bool tint: false
    property real tintAmount: 1
    property real tintKeyHue: -1 // the player's own main hue (0..1), -1 = unknown
    function tinted(c) {
        const col = Qt.color(c);
        const target = main.hslHue;
        // Grays stay gray, and a gray album (or none) leaves the player as it is.
        if (col.hslSaturation < 0.12 || col.hslHue < 0 || target < 0 || main.hslSaturation < 0.15)
            return col;
        // The whole palette turns together (a pink → purple gradient stays a two-color gradient).
        let shift = tintKeyHue >= 0 ? target - tintKeyHue : target - col.hslHue;
        shift -= Math.round(shift); // the short way around the color wheel
        let h = col.hslHue + shift * Math.max(0, Math.min(1, tintAmount));
        h -= Math.floor(h);
        return Qt.hsla(h, col.hslSaturation, col.hslLightness, col.a);
    }

    function color(token) {
        const m = /^auto:(\w+)(?:\/(\d+))?$/.exec(String(token));
        if (!m)
            return tint && typeof token === "string" && token.charAt(0) === "#" ? tinted(token) : token;
        let c = m[1] === "second" ? second : m[1] === "dark" ? dark : m[1] === "light" ? light : m[1] === "text" ? textColor : main;
        if (m[2] !== undefined)
            c = Qt.rgba(c.r, c.g, c.b, c.a * Math.min(100, Number(m[2])) / 100);
        return c;
    }

    // ---- lyrics: the real ones (Lyrics, when turned on) or sample lines with the sample songs ----
    readonly property var demoLyrics: [
        [qsTr("Coffee's gone cold but the screen is still warm"), qsTr("A little cursor blinking like a heartbeat"),
         qsTr("One more bug and then I'll call it a night"), qsTr("Rain on the window keeps time with the keys"),
         qsTr("Save the file, save the feeling"), qsTr("The cat's asleep on the warm laptop")],
        [qsTr("Pink clouds melting over the city"), qsTr("Sugar on my fingers, sunshine on my face"),
         qsTr("We could float all afternoon"), qsTr("Strawberry skies, don't come down"),
         qsTr("Count the sprinkles, lose the time"), qsTr("Sweet tooth, sweet tune")],
        [qsTr("Neon rain on an empty street"), qsTr("The arcade hums a song for two"),
         qsTr("Insert a coin, hold the light"), qsTr("Midnight blue and electric pink"),
         qsTr("High score, low lights"), qsTr("Drive until the city sleeps")]
    ]
    readonly property int demoLyricMs: 4200 // each sample line, after a short intro
    readonly property var demoLines: demoLyrics[((demoTrack % demoLyrics.length) + demoLyrics.length) % demoLyrics.length]
    readonly property int demoLyricStep: Math.floor((demoPos - 2600) / demoLyricMs) // -1 = the intro
    function demoLine(step) { return step < 0 ? "" : demoLines[step % demoLines.length]; }
    readonly property string demoLyricPrevious: demoLine(demoLyricStep - 1)
    readonly property string demoLyricCurrent: demoLine(demoLyricStep)
    readonly property string demoLyricNext: demoLine(demoLyricStep + 1)

    readonly property bool lyricsAvailable: useDemo || Lyrics.synced
    readonly property string lyricPrevious: useDemo ? demoLyricPrevious : Lyrics.previousLine
    readonly property string lyricCurrent: useDemo ? demoLyricCurrent : Lyrics.currentLine
    readonly property string lyricNext: useDemo ? demoLyricNext : Lyrics.nextLine
    readonly property bool lyricStarted: useDemo ? demoLyricStep >= 0 : Lyrics.currentIndex >= 0
    readonly property real lyricStart: useDemo ? 2600 + demoLyricStep * demoLyricMs : Lyrics.lineStart
    readonly property real lyricEnd: useDemo ? lyricStart + demoLyricMs : Lyrics.lineEnd

    // Every line with its timing (see Lyrics.timeline); the sample songs have word timing too.
    readonly property bool lyricsPlain: !useDemo && Lyrics.status === "plain"
    readonly property var lyricTimeline: useDemo ? demoTimeline : Lyrics.timeline
    // ms the lyrics come later (the Lyrics timing setting + this song's correction).
    readonly property int lyricsOffset: useDemo ? 0 : Lyrics.offset
    readonly property var demoTimeline: {
        const out = [{ start: 0, end: 2600, sweepEnd: 2200, text: "", words: [], gap: true, estimated: true }];
        for (let k = 0, t = 2600; t < demoLength; ++k, t += demoLyricMs) {
            const text = demoLines[k % demoLines.length];
            const sung = Math.min(demoLyricMs - 700, Math.max(1800, text.length * 80));
            const words = [];
            const re = /\S+/g;
            let m, letters = 0;
            while ((m = re.exec(text)) !== null)
                letters += m[0].length + 1;
            let at = t;
            re.lastIndex = 0;
            while ((m = re.exec(text)) !== null) {
                const len = sung * (m[0].length + 1) / letters;
                words.push({ s: Math.round(at), e: Math.round(at + len), i: m.index, n: m[0].length });
                at += len;
            }
            const next = Math.min(demoLength, t + demoLyricMs);
            out.push({ start: t, end: next, sweepEnd: t + sung, text: text, words: words, gap: false, estimated: false });
        }
        return out;
    }

    // Where the song is right now, to the millisecond: lyrics read it on every frame. (Media
    // extrapolates its own clock; the sample songs count from their last step.)
    property double demoStamp: Date.now()
    onDemoPosChanged: demoStamp = Date.now()
    onDemoPlayingChanged: demoStamp = Date.now()
    onRunningChanged: demoStamp = Date.now()
    function positionNow() {
        if (!useDemo)
            return Media.position;
        if (!demoPlaying || !running || demoHeld)
            return demoPos;
        return Math.min(demoLength, demoPos + Math.max(0, Math.min(1000, Date.now() - demoStamp)));
    }
    // A seek or a new song: lyrics jump there instead of scrolling through everything between.
    signal positionJumped()
    property Connections mediaJumps: Connections {
        target: Media
        function onPositionJumped() { if (!now.useDemo) now.positionJumped(); }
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
        running: now.running && now.useDemo && now.demoPlaying && !now.demoHeld
        // Real time since the last step (a late timer doesn't slow the sample song down).
        onTriggered: now.demoPos = (now.demoPos + Math.max(0, Math.min(1000, Date.now() - now.demoStamp))) % now.demoLength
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
            // The clock in pieces. The hour is written like in {time}, without its AM or PM.
            case "hour": {
                const f = now.locale.timeFormat(Locale.ShortFormat), h = now.clock.getHours();
                return String(/a/i.test(f) ? (h + 11) % 12 + 1 : h).padStart(/hh/i.test(f) ? 2 : 1, "0");
            }
            case "minute": return String(now.clock.getMinutes()).padStart(2, "0");
            case "weekday": return now.clock.toLocaleDateString(now.locale, "dddd");
            case "date": return now.clock.toLocaleDateString(now.locale, now.locale.name.startsWith("en") ? "MMM d" : "d MMM");
            case "volume": return Math.round(now.volume * 100) + "%";
            case "sleep": return now.sleepMinutes > 0 ? qsTr("%1 min").arg(now.sleepMinutes) : "";
            default: return m;
            }
        });
    }

    function seek(ms) {
        if (useDemo) { demoPos = Math.max(0, Math.min(demoLength, ms)); positionJumped(); } else Media.seek(ms);
    }

    signal galleryRequested()
    signal hideRequested()
    signal collapseRequested()
    signal menuRequested(point scenePos)
    // A wave across the whole player, from a point in scene coordinates.
    signal rippleRequested(point scenePos, color tint)
    // A short note on the player (why a button can't do anything here).
    signal hintRequested(string text)

    // Why shuffle / repeat do nothing with the music playing now.
    function unavailableHint(action) {
        if (needsExtension)
            return Bridge.connected
                ? qsTr("This site doesn't let the extension reach its %1 button").arg(action === "shuffle" ? qsTr("shuffle") : qsTr("repeat"))
                : qsTr("Browsers keep shuffle and repeat to themselves: install the browser extension (Settings → Music)");
        return qsTr("%1 doesn't let other apps change this").arg(playerName || qsTr("This app"));
    }

    function act(action) {
        switch (action) {
        case "volup": Media.changeSystemVolume(0.05); return;
        case "voldown": Media.changeSystemVolume(-0.05); return;
        case "mute": Media.toggleMute(); return;
        case "gallery": galleryRequested(); return;
        case "hide": hideRequested(); return;
        case "collapse": collapseRequested(); return;
        case "like":
            if (useDemo) demoLiked = !demoLiked; else Media.toggleLike();
            return;
        case "appvolup": Media.changeAppVolume(0.05); return;
        case "appvoldown": Media.changeAppVolume(-0.05); return;
        case "appmute": Media.toggleAppMute(); return;
        case "sleep":
            if (useDemo) demoSleep = demoSleep === 0 ? 15 : demoSleep === 15 ? 30 : demoSleep === 30 ? 60 : demoSleep === 60 ? 90 : 0;
            else Media.cycleSleepTimer();
            return;
        }
        if (useDemo) {
            if (action === "playpause") demoPlaying = !demoPlaying;
            else if (action === "shuffle") demoShuffle = !demoShuffle;
            else if (action === "repeat") demoLoop = demoLoop === "None" ? "Playlist" : demoLoop === "Playlist" ? "Track" : "None";
            else if (action === "next" || action === "previous") { demoPos = 0; demoTrack += action === "next" ? 1 : -1; }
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
