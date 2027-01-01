import QtQuick
import "Layout.js" as Sizing

// Wraps every element: position/size, glow/shadow, continuous animation, "react to sound",
// "follows the song", when it shows up (always, only while playing, only on hover…) and what a
// click does.
// All of this works the same for EVERY element type.
Item {
    id: host
    property var el
    property var now
    property var assets
    property bool editMode
    property bool picked: false // in the editor: the layer being edited, drawn at any moment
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
        default: return needle(rc.source);
        }
    }
    function needle(source) {
        const at = source === "vu" ? Audio.vu : source === "vuLeft" ? Audio.vuLeft : source === "vuRight" ? Audio.vuRight : 0;
        return preview && at < 0.01 ? restNeedle(source) : at;
    }
    // In a gallery card, with no sound to measure: about where music holds it.
    function restNeedle(source) { return source === "vu" ? 0.52 : source === "vuLeft" ? 0.55 : source === "vuRight" ? 0.48 : 0; }

    // ---- follows the song: its place, angle, size and opacity go with the song's time or the volume ----
    readonly property var fo: el && el.follow ? el.follow : ({})
    readonly property bool follows: !!fo.source && fo.source !== "none"
    // How far along the way it is, from 0 to 1. Dragging the progress bar takes it along.
    readonly property real followAt: {
        if (!follows || !now)
            return 0;
        let at = 0;
        if (fo.source === "position")
            at = now.scrub >= 0 ? now.scrub : now.length > 0 ? now.position / now.length : 0;
        else if (fo.source === "playing")
            at = now.playing ? 1 : 0;
        else if (fo.source === "volume")
            at = now.appMuted ? 0 : now.appVolume;
        else
            at = live ? needle(fo.source) : preview ? restNeedle(fo.source) : 0;
        const from = fo.from || 0, to = fo.to === undefined ? 1 : fo.to;
        return from === to ? (at >= to ? 1 : 0) : Math.max(0, Math.min(1, (at - from) / (to - from)));
    }
    property real followT: 0
    // About how many pixels of the screen it covers on the way from 0 to 1 (a full fade counts as 32).
    readonly property real followReach: !follows ? 0 : Math.abs(fo.opacity || 0) * 32 + (Math.abs(fo.x || 0) + Math.abs(fo.y || 0)
        + (Math.abs(fo.turn || 0) * Math.PI / 180 + Math.abs((fo.size === undefined ? 1 : fo.size) - 1))
        * Math.hypot(Math.max(originX, 1 - originX) * width, Math.max(originY, 1 - originY) * height)) // (its farthest corner)
        * pixelScale * Screen.devicePixelRatio
    NumberAnimation {
        id: followEase
        target: host
        property: "followT"
        duration: host.fo.source === "playing" ? 700 : 260
    }
    // Less than a few pixels to go: a quarter of a pixel at a time looks as smooth as 60 pictures
    // a second, and most of those pictures are never drawn.
    Timer {
        id: followSteps
        property real to
        property int left
        repeat: true
        onTriggered: {
            host.followT += (to - host.followT) / Math.max(1, left);
            if (--left <= 0)
                stop();
        }
        function go(at, n) {
            stop();
            to = at;
            interval = 240 / n; // (there before the next one comes)
            left = n;
            start();
        }
    }
    // The song's time comes four times a second: the steps between are smoothed, unless they are
    // too small to see (then nothing has to be drawn in between), and jumps are eased. It goes
    // straight there while a hand moves it, with "Reduce motion", and while the player is hidden.
    function follow() {
        const to = followAt, step = Math.abs(to - followT), pixels = step * followReach;
        const byTime = fo.source === "position";
        // (a VU needle has its own way of moving; it only eases down when the music pauses)
        const held = !!now && (byTime ? now.scrub >= 0 : fo.source === "volume" ? now.volumeHeld : fo.source === "playing" ? preview && !live : live);
        const ms = byTime && now ? step * Math.abs((fo.to === undefined ? 1 : fo.to) - (fo.from || 0)) * now.length : 0;
        followEase.stop();
        followSteps.stop();
        if (!placed || still || held || pixels <= 0.25 || (!live && now && now.playing)) {
            followT = to;
        } else if (byTime && ms < 1000 && pixels < 2.5) {
            followSteps.go(to, Math.ceil(pixels / 0.25));
        } else {
            followEase.to = to;
            followEase.easing.type = byTime && ms < 1000 ? Easing.Linear : Easing.OutCubic;
            followEase.start();
        }
    }
    property bool placed: false // (nothing eases in when the player opens)
    onFollowAtChanged: follow()
    Component.onCompleted: { followT = followAt; placed = true; wasSeen = inSight; }
    readonly property real followX: (fo.x || 0) * followT * (el && el.w > 0 ? width / el.w : 1)
    readonly property real followY: (fo.y || 0) * followT * (el && el.h > 0 ? height / el.h : 1)
    readonly property real followTurn: (fo.turn || 0) * followT
    // The area changes evenly, not the width: that is how tape winds on a reel.
    readonly property real followScale: follows && fo.size !== undefined ? Math.sqrt(Math.max(0, 1 + followT * (fo.size * fo.size - 1))) : 1
    readonly property real restOpacity: Math.max(0, Math.min(1, (el && el.opacity !== undefined ? el.opacity : 1)
                                                                + (follows ? (fo.opacity || 0) * followT : 0)))
    // Faded out completely: not drawn at all, and no clicks.
    readonly property bool gone: follows && !!fo.opacity && restOpacity < 0.002

    // The point it turns and grows around, for everything that turns or grows it (its own
    // rotation, following, reacting, animations): the middle, or the end a sway or a pendulum is
    // fixed by, or the one chosen in "Follows the song".
    readonly property real usualY: animType === "sway" ? 1 : animType === "swing" ? 0 : 0.5
    readonly property real originX: follows && fo.originX !== undefined ? fo.originX : 0.5
    readonly property real originY: follows && fo.originY !== undefined ? fo.originY : usualY
    // Qt only turns things around a corner, a side or the middle. So it turns around the usual
    // point and is then moved so that the chosen one is what stayed in place.
    readonly property point pivot: {
        const dx = (originX - 0.5) * width, dy = (originY - usualY) * height;
        if (dx === 0 && dy === 0)
            return Qt.point(0, 0);
        const a = rotation * Math.PI / 180, c = Math.cos(a) * scale, s = Math.sin(a) * scale;
        return Qt.point(dx - dx * c + dy * s, dy - dx * s - dy * c);
    }
    // For the editor's selection: where a point of the element (fx, fy: from 0 to 1 across it) is
    // drawn, measured from its x and y, were it w × h. Dancing doesn't count, only where it rests.
    readonly property real restRotation: (el ? el.rotation || 0 : 0) + followTurn
    function restPoint(fx, fy, w, h) {
        const a = restRotation * Math.PI / 180, c = Math.cos(a) * followScale, s = Math.sin(a) * followScale;
        const dx = (fx - originX) * w, dy = (fy - originY) * h;
        return Qt.point(followX + originX * w + dx * c - dy * s, followY + originY * h + dx * s + dy * c);
    }

    // ---- when it shows up ----
    // (a gallery card always has words to show: the sample ones, see LyricsElement)
    readonly property bool hasLyrics: preview || !!(now && now.hasLyrics)
    readonly property bool hasArt: !!now && String(now.artUrl) !== ""
    readonly property bool shownNow: fitsView && (picked || showMode === "always"
        || (showMode === "playing" && !!now && now.playing)
        || (showMode === "paused" && !!now && !now.playing)
        || (showMode === "pausedrest" && !!now && !now.playing && !hovered)
        || (showMode === "hover" && hovered)
        || (showMode === "nothover" && !hovered)
        || (showMode === "lyrics" && hasLyrics) || (showMode === "nolyrics" && !hasLyrics)
        || (showMode === "art" && hasArt) || (showMode === "noart" && !hasArt)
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
    readonly property bool animRuns: live && (an.when !== "music" || (!!now && now.playing))
    readonly property string animType: still && an.type !== "breathe" ? "none" : an.type || "none"
    readonly property real animAmount: (an.amount === undefined ? 1 : an.amount) * (an.beatSync && host.live ? 0.3 + Audio.bass * 1.4 : 1)
    property real phase: 0
    NumberAnimation on phase {
        running: host.animType !== "none" && host.visible && !host.motorized
        paused: running && !host.animRuns
        from: 0
        to: 1
        duration: 2000 / Math.max(0.05, Math.min(10, host.an.speed || 1))
        loops: Animation.Infinite
    }
    // What spins only while the music plays starts and stops like a motor.
    readonly property bool motorized: animType === "spin" && an.when === "music"
    Loader {
        id: motor
        active: host.motorized
        sourceComponent: Motor {
            on: host.animRuns && host.visible
            turnSeconds: 2 / Math.max(0.05, Math.min(10, host.an.speed || 1))
        }
    }
    readonly property real wave1: Math.sin(phase * Math.PI * 2)
    readonly property real animX: animType === "shake" ? Math.sin(phase * Math.PI * 18) * 2.5 * animAmount : 0
    readonly property real animY: animType === "float" ? wave1 * 5 * animAmount
        : animType === "bounce" ? -Math.abs(Math.sin(phase * Math.PI * 2)) * 10 * animAmount : 0
    readonly property real animRot: animType === "sway" ? wave1 * 7 * animAmount
        : animType === "swing" ? wave1 * 14 * animAmount
        : animType === "wiggle" ? Math.sin(phase * Math.PI * 8) * 3.5 * animAmount
        : animType === "spin" ? (motorized ? (motor.item ? motor.item.angle : 0) : phase * 360) * (an.reverse ? -1 : 1) : 0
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
        && !(follows && (fo.x || fo.y || fo.turn || (fo.size !== undefined && fo.size !== 1)))

    x: box.x
    y: box.y
    width: box.w
    height: box.h
    visible: !!el && el.visible !== false && showFactor > 0.001 && !gone
    opacity: restOpacity * (1 - (rc.opacity || 0) * (1 - rv)) * animOpacity * showFactor
    rotation: restRotation + (rc.rotate || 0) * rv + animRot
    scale: (1 + Math.max(0, Math.min(2, rc.scale || 0)) * rv) * animScale * followScale
    transformOrigin: animType === "sway" ? Item.Bottom : animType === "swing" ? Item.Top : Item.Center
    transform: Translate {
        x: host.animX + host.followX + host.pivot.x
        y: -(host.rc.bounce || 0) * host.rv + host.animY + host.followY + host.pivot.y
    }

    // ---- glow / shadow: drawn behind the element, which itself stays crisp ----
    readonly property real glowAmount: Math.min(1, (fx.glow || 0) + (rc.glow || 0) * rv)
    readonly property bool wantsGlow: (fx.glow || 0) > 0 || (rc.glow || 0) > 0 || (fx.shadowY || 0) !== 0 || (fx.shadowX || 0) !== 0
                                      || (fx.outlineWidth || 0) > 0
    Loader {
        active: host.wantsGlow && !!loader.item
        z: -1
        sourceComponent: GlowFx {
            source: loader
            color: host.now && host.fx.glowColor ? host.now.color(host.fx.glowColor) : (host.fx.glowColor || "#aaff8fc7")
            // Softness: chosen by hand (px), or following the amount.
            radius: host.fx.blur > 0 ? host.fx.blur : 5 + 30 * Math.max(0.05, host.glowAmount)
            outlineWidth: host.fx.outlineWidth || 0
            offsetX: host.fx.shadowX || 0
            offsetY: host.fx.shadowY || 0
            // Spread makes it denser, so it reaches further before fading. (An outline alone casts nothing.)
            strength: host.glowAmount <= 0 && !host.fx.shadowX && !host.fx.shadowY ? 0 : (0.55 + host.glowAmount * 2.2) * (1 + (host.fx.spread || 0) * 2.5)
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
    // The HTML element pulls in Chromium (Qt WebEngine): it only loads once it has to be seen. In
    // the gallery that is while the mouse is on the card; in a player, from the first time the
    // layer shows up (one that comes and goes stays ready) until it is switched off.
    readonly property bool inSight: visible && !(now && now.frozen)
    property bool wasSeen: false
    onInSightChanged: if (inSight) wasSeen = true
    readonly property bool webWanted: type === "html" && (preview ? hovered : wasSeen && !!el && el.visible !== false)
    Loader {
        id: htmlLoader
        anchors.fill: parent
        readonly property bool wanted: host.webWanted && Skins.webEnabled
        onWantedChanged: sync()
        Component.onCompleted: sync()
        function sync() {
            if (wanted && !item)
                setSource(Qt.resolvedUrl("HtmlElement.qml"), { host: host });
            else if (!wanted && item)
                source = "";
        }
    }

    // Just an outline where it would be: in a gallery card at rest, with HTML turned off
    // (NECO_NO_WEB) or without Qt WebEngine.
    Rectangle {
        anchors.fill: parent
        visible: host.type === "html" && !htmlLoader.item && (host.preview || !Skins.webEnabled || htmlLoader.status === Loader.Error)
        color: "#1a808080"
        border.color: "#80808080"
        radius: 4
        Text {
            anchors.centerIn: parent
            visible: implicitWidth + 8 < parent.width && implicitHeight < parent.height
            text: "HTML"
            color: "#c0808080"
            font.pixelSize: 12
        }
    }

    // Clicking any element can become a control (e.g. clicking the cover pauses the music).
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
    Component { id: cText; TextElement { hovered: host.hovered; el: host.el; now: host.now; assets: host.assets; editMode: host.editMode; live: host.live; pixelScale: host.pixelScale; steady: host.steady; preview: host.preview } }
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
