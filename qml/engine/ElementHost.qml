import QtQuick
import "Layout.js" as Sizing

// Wraps every element: position/size, glow/shadow, continuous animation, "react to sound",
// when it shows up (always, only while playing, only on hover…) and what a click does.
// All of this works the same for EVERY element type.
Item {
    id: host
    property var el
    property var now
    property var assets
    property bool editMode
    property bool live: true
    property real pixelScale: 1
    property bool hovered: false
    property bool preview: false
    // Resizable players: designed size vs. the size it is shown at (constraints place the element).
    property real designWidth: 0
    property real designHeight: 0
    property real viewWidth: designWidth
    property real viewHeight: designHeight
    readonly property var box: Sizing.place(el, designWidth, designHeight, viewWidth, viewHeight)
    // Responsive: an element can hide itself when the player gets too small for it.
    readonly property bool fitsView: !el || ((!(el.hideBelowW > 0) || viewWidth >= el.hideBelowW)
                                             && (!(el.hideBelowH > 0) || viewHeight >= el.hideBelowH))

    readonly property string type: el ? el.type : ""
    readonly property var fx: el && el.fx ? el.fx : ({})
    // "Reduce motion": the music can still brighten, fade or light it up, but nothing moves it, and
    // of its own animations only breathing (a fade) stays.
    readonly property bool still: !!now && !!now.reduceMotion
    readonly property var rc: {
        const r = el && el.react ? el.react : ({});
        return still ? Object.assign({}, r, { scale: 0, rotate: 0, bounce: 0 }) : r;
    }
    readonly property var an: el && el.anim ? el.anim : ({})
    readonly property string showMode: el && el.show ? el.show : "always"
    readonly property string clickAction: el && el.click ? el.click : "none"

    // ---- react to sound ----
    // (only while live: a gallery card at rest doesn't follow the sound, so it costs nothing)
    readonly property real rv: {
        if (!host.live)
            return 0;
        switch (rc.source) {
        case "bass": return Audio.bass;
        case "mid": return Audio.mid;
        case "treble": return Audio.treble;
        case "level": return Audio.level;
        case "beat": return Audio.beat;
        default: return 0;
        }
    }

    // ---- when it shows up ----
    // (a gallery card always has words to show: the sample ones, see LyricsElement)
    readonly property bool hasLyrics: preview || (!!now && now.hasLyrics)
    readonly property bool shownNow: fitsView && (editMode || showMode === "always"
        || (showMode === "playing" && !!now && now.playing)
        || (showMode === "paused" && !!now && !now.playing)
        || (showMode === "hover" && hovered)
        || (showMode === "nothover" && !hovered)
        || (showMode === "lyrics" && hasLyrics) || (showMode === "nolyrics" && !hasLyrics)
        || (showMode === "songchange" && (songMoment || hovered || preview)))
    // "When the song changes": a few seconds with every new song (and the first one), like the
    // title card a music video or a karaoke screen opens with. The mouse brings it back.
    // Picking it in the editor counts as a new song too: it shows up for its moment right away.
    property int songMomentMs: 6000
    readonly property bool songMoment: showMode === "songchange" && songMomentOn
    property bool songMomentOn: true
    function startSongMoment() {
        songMomentOn = true;
        songMomentTimer.restart();
    }
    onShowModeChanged: {
        if (showMode === "songchange")
            startSongMoment();
    }
    Timer {
        id: songMomentTimer
        running: host.showMode === "songchange"
        interval: host.songMomentMs
        onTriggered: host.songMomentOn = false
    }
    Connections {
        target: host.showMode === "songchange" ? host.now : null
        function onTrackSerialChanged() { host.startSongMoment(); }
    }
    property real showFactor: shownNow ? 1 : 0
    Behavior on showFactor { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // ---- continuous animation ----
    // Pausing (instead of stopping) keeps the pose: nothing jumps when the player starts moving again.
    readonly property string animType: still && an.type !== "breathe" ? "none" : an.type || "none"
    readonly property real animAmount: (an.amount === undefined ? 1 : an.amount) * (an.beatSync && host.live ? 0.3 + Audio.bass * 1.4 : 1)
    property real phase: 0
    NumberAnimation on phase {
        running: host.animType !== "none" && host.visible
        paused: running && !host.live
        from: 0
        to: 1
        duration: 2000 / Math.max(0.05, Math.min(10, host.an.speed || 1))
        loops: Animation.Infinite
    }
    readonly property real wave1: Math.sin(phase * Math.PI * 2)
    readonly property real animX: animType === "shake" ? Math.sin(phase * Math.PI * 18) * 2.5 * animAmount : 0
    readonly property real animY: animType === "float" ? wave1 * 5 * animAmount
        : animType === "bounce" ? -Math.abs(Math.sin(phase * Math.PI * 2)) * 10 * animAmount : 0
    readonly property real animRot: animType === "sway" ? wave1 * 7 * animAmount
        : animType === "swing" ? wave1 * 14 * animAmount
        : animType === "wiggle" ? Math.sin(phase * Math.PI * 8) * 3.5 * animAmount
        : animType === "spin" ? phase * 360 : 0
    readonly property real animScale: animType === "pulse" ? 1 + wave1 * 0.05 * animAmount
        : animType === "heartbeat" ? 1 + heartbeat(phase) * 0.1 * animAmount : 1
    readonly property real animOpacity: animType === "breathe" ? 1 - (0.5 + 0.5 * wave1) * 0.45 * Math.min(1, animAmount)
        : animType === "blink" ? (phase % 1 < 0.5 ? 1 : 1 - 0.85 * Math.min(1, animAmount)) : 1
    function heartbeat(t) { // ba-dum… pause
        const a = Math.max(0, Math.sin(t * Math.PI * 8));
        return t < 0.25 ? a : 0;
    }

    // Nothing moves, rotates or scales this element: its text can use hinted, pixel-exact glyphs.
    readonly property bool steady: Math.abs(pixelScale - 1) < 0.001 && !(el && el.rotation)
        && ["none", "breathe", "blink"].indexOf(animType) >= 0
        && !(rc.scale) && !(rc.rotate) && !(rc.bounce)

    x: box.x
    y: box.y
    width: box.w
    height: box.h
    visible: !!el && el.visible !== false && showFactor > 0.001
    opacity: (el && el.opacity !== undefined ? el.opacity : 1) * (1 - (rc.opacity || 0) * (1 - rv)) * animOpacity * showFactor
    rotation: (el ? el.rotation || 0 : 0) + (rc.rotate || 0) * rv + animRot
    scale: (1 + Math.max(0, Math.min(2, rc.scale || 0)) * rv) * animScale
    transformOrigin: animType === "sway" ? Item.Bottom : animType === "swing" ? Item.Top : Item.Center
    transform: Translate { x: host.animX; y: -(host.rc.bounce || 0) * host.rv + host.animY }

    // ---- glow / shadow: drawn behind the element, which itself stays crisp ----
    readonly property real glowAmount: Math.min(1, (fx.glow || 0) + (rc.glow || 0) * rv)
    readonly property bool wantsGlow: (fx.glow || 0) > 0 || (rc.glow || 0) > 0 || (fx.shadowY || 0) !== 0 || (fx.shadowX || 0) !== 0
    Loader {
        active: host.wantsGlow && !!loader.item
        z: -1
        sourceComponent: GlowFx {
            source: loader
            color: host.now && host.fx.glowColor ? host.now.color(host.fx.glowColor) : (host.fx.glowColor || "#aaff8fc7")
            // Softness: chosen by hand (px), or following the amount.
            radius: host.fx.blur > 0 ? host.fx.blur : 5 + 30 * Math.max(0.05, host.glowAmount)
            offsetX: host.fx.shadowX || 0
            offsetY: host.fx.shadowY || 0
            // Spread makes it denser, so it reaches further before fading.
            strength: (0.55 + host.glowAmount * 2.2) * (1 + (host.fx.spread || 0) * 2.5)
            pixelScale: host.pixelScale
        }
    }

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: {
            switch (host.type) {
            case "frame": return cFrame;
            case "cover": return cCover;
            case "text": return cText;
            case "progress": return cProgress;
            case "button": return cButton;
            case "visualizer": return cVisualizer;
            case "orb": return cOrb;
            case "sticker": return cSticker;
            case "particles": return cParticles;
            case "liquid": return cLiquid;
            case "volume": return cVolume;
            case "lyrics": return cLyrics;
            default: return null;
            }
        }
    }
    // The HTML element pulls in Chromium (Qt WebEngine): it only loads if a player uses it.
    Loader {
        id: htmlLoader
        anchors.fill: parent
        readonly property bool wanted: host.type === "html" && Skins.webEnabled
        onWantedChanged: sync()
        Component.onCompleted: sync()
        function sync() {
            if (wanted && !item)
                setSource(Qt.resolvedUrl("HtmlElement.qml"), { host: host });
            else if (!wanted && item)
                source = "";
        }
    }

    Rectangle { // HTML turned off (NECO_NO_WEB) or Qt WebEngine missing: just an outline where it would be
        anchors.fill: parent
        visible: host.type === "html" && (!Skins.webEnabled || htmlLoader.status === Loader.Error)
        color: "#22b07cff"
        border.color: "#b07cff"
        radius: 8
    }

    // Clicking any element can become a control (e.g. clicking the kitty pauses the music).
    MouseArea {
        anchors.fill: parent
        enabled: !host.editMode && host.clickAction !== "none" && host.type !== "button" && !!host.now
        visible: enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: host.now.act(host.clickAction)
    }

    readonly property var content: loader.item

    Component { id: cFrame; FrameElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cCover; CoverElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cText; TextElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cProgress; ProgressElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cButton; ButtonElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cVisualizer; VisualizerElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cOrb; OrbElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cSticker; StickerElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cLiquid; LiquidElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cVolume; VolumeElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cLyrics; LyricsElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
    Component { id: cParticles; ParticlesElement { el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
}
