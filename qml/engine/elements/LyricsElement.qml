import QtQuick
import "Schema.js" as Schema

// Lyrics, following the song. With lines around the one being sung, they scroll like a list: every
// line keeps its own place, glides up as the song goes on, grows when it is sung and lights up
// word by word (or with an estimate of the singing when the lyrics have no word timing). With only
// the line being sung, it changes with the text transitions instead.
ElementBase {
    id: root

    // ---- settings (players made before 1.4 say "lines": "1"/"3" and "karaoke": true/false) ----
    function intSetting(key, legacy, lo, hi) {
        const x = p[key];
        const n = x === undefined || x === null ? legacy : Number(x);
        return Math.max(lo, Math.min(hi, Math.round(isFinite(n) ? n : legacy)));
    }
    function numSetting(key, lo, hi) {
        const n = Number(raw(key));
        return Math.max(lo, Math.min(hi, isFinite(n) ? n : Number(Schema.def("lyrics", key))));
    }
    readonly property int linesBefore: intSetting("linesBefore", p.lines === "1" ? 0 : 1, 0, 10)
    readonly property int linesAfter: intSetting("linesAfter", p.lines === "1" ? 0 : 1, 0, 10)
    readonly property bool oneLine: linesBefore === 0 && linesAfter === 0
    readonly property string highlight: p.highlight !== undefined && p.highlight !== null ? String(p.highlight)
                                      : p.karaoke === true ? "auto" : p.karaoke === false ? "none" : String(raw("highlight"))
    readonly property string overflowMode: String(raw("overflow"))
    readonly property string align: String(raw("align"))
    readonly property real mainSize: Math.max(1, Math.min(400, v("size")))
    readonly property real otherScale: Math.max(0.1, Math.min(2, v("otherScale")))
    readonly property color mainColor: v("color")
    readonly property color otherColor: v("otherColor")
    readonly property color pastColor: { const c = v("pastColor"); return c ? c : otherColor; }
    readonly property color litColor: v("karaokeColor")
    // The sung words change color, or get a highlighter mark behind them.
    readonly property bool marker: raw("highlightStyle") === "marker"
    readonly property real lineSpacing: numSetting("lineSpacing", 0, 5) * mainSize
    readonly property bool upperFocus: raw("focus") === "upper"
    readonly property real distanceDim: numSetting("distanceDim", 0, 1)
    readonly property real distanceBlur: numSetting("distanceBlur", 0, 1)
    readonly property real sweepSoftness: numSetting("sweepSoftness", 0, 4)
    readonly property real glow: numSetting("glow", 0, 1)
    readonly property bool stagger: !!raw("stagger")
    readonly property bool smoothScroll: raw("scroll") !== "instant" && !(now && now.reduceMotion)
    readonly property real scrollTime: numSetting("scrollTime", 0, 5000)
    readonly property string gapIndicator: String(raw("gapIndicator"))
    readonly property real gapMinMs: numSetting("gapMin", 0.5, 60) * 1000
    readonly property bool uppercase: !!raw("uppercase")
    readonly property real letterSpacing: numSetting("spacing", -50, 200)
    readonly property bool italic: !!raw("italic")
    readonly property int fontWeight: Number(raw("weight"))
    readonly property int outlineStyle: raw("outline") === "outline" ? Text.Outline : raw("outline") === "raised" ? Text.Raised
                                      : raw("outline") === "sunken" ? Text.Sunken : Text.Normal
    readonly property color outlineColor: v("outlineColor")
    readonly property string fontRef: String(raw("font"))
    readonly property string fontFamily: fontRef.startsWith("asset:") ? (fontLoader.status === FontLoader.Ready ? fontLoader.font.family : appFont.font.family)
                                                                      : (fontRef || appFont.font.family)
    // Monospaced, pixel and segment faces keep one letter per cell (no "fi" ligature).
    readonly property var fontFeatures: /mono|vt323|press start|dseg|pixel/i.test(fontFamily) ? { "liga": 0, "calt": 0 } : ({})
    TextMetrics { id: appFont }
    FontLoader { id: fontLoader; source: root.fontRef.startsWith("asset:") ? root.assetUrl(root.fontRef) : "" }

    // ---- what there is to show ----
    readonly property bool realLyrics: !!now && now.lyricsAvailable
    // A gallery card has no lyrics to show without music: it shows the sample lines.
    readonly property bool sample: preview && !realLyrics && !!now
    readonly property bool plain: !!now && !realLyrics && !sample && now.lyricsPlain && raw("plainLyrics") !== "hide"
    readonly property bool showing: realLyrics || sample || plain
    readonly property var timeline: !showing ? [] : sample ? now.demoTimeline : now.lyricTimeline
    // The items in the view: the lines, and the breaks long enough to show (as the player asks).
    readonly property var items: {
        const out = [];
        const t = timeline || [];
        for (let i = 0; i < t.length; ++i) {
            const e = t[i];
            if (e.gap && (oneLine || gapIndicator === "none" || e.end - e.start < gapMinMs))
                continue;
            out.push(e);
        }
        return out;
    }

    // How many lines (breaks not counted) come before each item: "lines before/after" count lines.
    readonly property var ranks: {
        const out = new Array(items.length);
        let n = 0;
        for (let i = 0; i < items.length; ++i) {
            out[i] = n;
            if (!items[i].gap)
                ++n;
        }
        return out;
    }
    // Distance in lines from the item being sung (a break being "sung" sits between two lines).
    function lineDistance(j) {
        const f = focusIndex;
        if (j === f || !items[f])
            return j - f;
        return ranks[j] - ranks[f] + (j > f && items[f].gap ? 1 : 0);
    }

    // Lines without timing are all shown (they scroll by as one list); timed ones near the line
    // being sung (see the view).
    function near(j) {
        if (plain)
            return true;
        const dl = lineDistance(j);
        return dl >= -linesBefore - 2 && dl <= linesAfter + 2;
    }

    // Only in the editor: why it is empty. The player itself stays quiet.
    readonly property string hint: {
        if (!editMode || realLyrics || plain || !now)
            return "";
        if (!Lyrics.online)
            return qsTr("Lyrics are off. Turn on “Fetch lyrics online” in Settings → Music.");
        if (Lyrics.status === "loading")
            return qsTr("Looking for the lyrics…");
        if (Lyrics.status === "plain")
            return qsTr("This song only has lyrics without timing.");
        if (Lyrics.status === "instrumental")
            return qsTr("This song is instrumental.");
        if (Lyrics.status === "error")
            return qsTr("Couldn't reach lrclib.net. Lyrics come back with the next song.");
        if (Lyrics.status === "notfound")
            return qsTr("No synced lyrics found for this song.");
        return qsTr("The lyrics of the song that plays show up here.");
    }

    // The player on screen with lyrics turned off: one faint line saying how to get them, instead
    // of an empty space.
    readonly property bool offHint: !editMode && !preview && !realLyrics && !!now && Lyrics.status === "off"

    // ---- the clock: where the lyrics are, to the millisecond ----
    // Lines move up a moment before they are sung (the eye needs it); the light follows the song.
    readonly property int leadMs: 200
    property real clock: 0
    readonly property bool flowing: live && visible && !preview && !!now && now.playing && showing && width > 0
    function timeNow() {
        if (!now)
            return 0;
        if (preview && (sample || now.useDemo)) {
            // A still picture: the sample line half sung.
            const i = indexAt(now.demoPos);
            const e = items[Math.max(0, i)];
            return e ? e.start + 0.45 * Math.max(0, e.sweepEnd - e.start) : 0;
        }
        return now.positionNow() - now.lyricsOffset;
    }
    // Read on every frame only while something follows the song continuously (a sweep, the dots
    // of a break, lyrics without timing scrolling by); otherwise the clock is read once more when
    // the next thing happens (a line comes in, a light starts or ends), counted at the song's speed.
    property bool continuous: false
    readonly property bool everyFrame: flowing && continuous
    FrameAnimation {
        running: root.everyFrame
        onTriggered: root.tick()
    }
    Timer {
        id: nextChange
        onTriggered: root.tick()
    }
    onFlowingChanged: tick()
    onHighlightChanged: tick()
    Connections {
        target: root.now
        ignoreUnknownSignals: true // (stand-ins in the tests have no speed)
        function onPositionChanged() { root.tick(); }
        function onPlayingChanged() { root.tick(); }
        function onPositionJumped() { root.jumpNext = true; root.tick(); }
        function onRateChanged() { root.tick(); }
        function onLyricsOffsetChanged() { root.tick(); }
    }
    // After every tick: every frame from now on, or a wake-up at the next change (or nothing while
    // the song stands still).
    function planNext() {
        let moving = false, next = Infinity;
        if (flowing && showing && plain) {
            moving = raw("plainLyrics") === "scroll" && now.length > 0;
        } else if (flowing && showing) {
            const c = clock, f = focusIndex, n = items.length;
            const lit = highlight !== "none";
            for (let j = Math.max(0, f - 1); j <= Math.min(n - 1, f + 1); ++j) {
                const e = items[j];
                if (e.gap) {
                    if (j === f && !waiting)
                        moving = true; // the dots fill up and breathe
                    continue;
                }
                if (!lit || e.start < 0)
                    continue;
                if (c < e.start)
                    next = Math.min(next, e.start);
                else if (c < e.sweepEnd && highlight !== "line")
                    moving = true;
                else if (c < e.sweepEnd)
                    next = Math.min(next, e.sweepEnd);
            }
            // The next item comes in a moment before it is sung.
            const coming = items[waiting ? f : f + 1];
            if (coming)
                next = Math.min(next, coming.start - leadMs);
        }
        continuous = moving;
        if (moving || !isFinite(next)) {
            nextChange.stop();
            return;
        }
        const rate = now && now.rate > 0 ? now.rate : 1;
        nextChange.interval = Math.max(1, Math.min(600000, Math.ceil((next - clock) / rate) + 1));
        nextChange.restart();
    }

    // ---- which line is being sung ----
    property int focusIndex: 0
    property bool waiting: true // before the first line: it waits, dimmed, where it will be sung
    property bool jumpNext: true
    property int direction: 1
    function indexAt(ms) {
        let lo = 0, hi = items.length - 1, found = -1;
        while (lo <= hi) {
            const mid = (lo + hi) >> 1;
            if (items[mid].start <= ms) {
                found = mid;
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return found;
    }
    function tick() {
        if (!now || !showing) {
            planNext();
            return;
        }
        clock = timeNow();
        if (plain) {
            plainOffset = raw("plainLyrics") === "scroll" && now.length > 0
                        ? Math.max(0, Math.min(1, clock / now.length)) * Math.max(0, contentHeight - height) : 0;
        } else {
            const i = indexAt(clock + leadMs);
            setFocus(Math.max(0, i), i < 0);
        }
        planNext();
    }
    function setFocus(i, wait) {
        if (i === focusIndex && wait === waiting && !jumpNext)
            return;
        const step = i - focusIndex;
        // A seek, a jump of more than one line, or the first time: straight there.
        const jump = jumpNext || Math.abs(step) > 1 || !smoothScroll;
        jumpNext = false;
        if (step !== 0)
            direction = step > 0 ? 1 : -1;
        // Never longer than most of the time until the next change.
        const prev = items[Math.min(i, focusIndex)], next = items[Math.max(i, focusIndex)];
        const span = prev && next && next !== prev ? next.start - prev.start : scrollTime / 0.8;
        moveDur = Math.round(Math.max(0, Math.min(scrollTime, 0.8 * span)));
        focusIndex = i;
        waiting = wait;
        relayout(jump);
        if (jump && step !== 0 && smoothScroll && placed)
            stackFade.restart();
        placed = true;
    }

    // ---- the layout: every item stacked, the one being sung at the focus point ----
    readonly property real focusY: height / 2
    property var layoutY: []
    property var layoutS: []
    property bool animated: true
    property bool placed: false
    property int moveDur: 480
    readonly property var smoothCurve: [0.32, 0.72, 0, 1, 1, 1]
    readonly property string easingName: String(raw("scrollEasing"))
    readonly property int easingType: easingName === "bounce" ? Easing.OutBack : easingName === "linear" ? Easing.Linear : Easing.BezierSpline
    readonly property var bezier: smoothCurve
    property real contentHeight: 0
    property real plainOffset: 0
    property bool relayoutPending: false
    function relayoutSoon() {
        if (!relayoutPending) {
            relayoutPending = true;
            relayoutTimer.start();
        }
    }
    // (a timer of its own rather than Qt.callLater: it goes away with the element, so a view
    // closed meanwhile never runs it)
    Timer {
        id: relayoutTimer
        interval: 0
        onTriggered: root.relayoutDue()
    }
    function relayoutDue() {
        relayoutPending = false;
        if (!placed) { // new lyrics: everything straight in place
            jumpNext = true;
            tick();
        }
        relayout(!placed);
    }
    function relayout(instant) {
        const n = items.length;
        if (!n || oneLine && !plain) {
            layoutY = []; layoutS = [];
            return;
        }
        const f = Math.max(0, Math.min(n - 1, focusIndex));
        const hs = new Array(n), ss = new Array(n), ys = new Array(n);
        for (let j = 0; j < n; ++j) {
            const holder = rep.itemAt(j), it = holder ? holder.item : null;
            let h = it ? it.layoutH : Math.ceil(mainSize * 1.4); // (not made yet: about one row)
            const s = plain || (j === f && !waiting) ? 1 : j === f && waiting ? 1 : otherScale;
            if (items[j].gap && (j !== f || waiting))
                h = 0; // a break takes room only while it is on
            hs[j] = h * s;
            ss[j] = s;
        }
        if (plain) {
            let y = 0;
            for (let j = 0; j < n; ++j) {
                ys[j] = y;
                y += hs[j] + lineSpacing;
            }
            contentHeight = y - lineSpacing;
        } else {
            // Upper third: the line being sung starts right under room for the lines before it
            // (one row each, as tall as the rows really are, so no row is sliced at the top); in
            // the middle: centered.
            const fh = rep.itemAt(f), fl = fh ? fh.item : null;
            const row = fl && !items[f].gap ? fl.rowH : Math.ceil(mainSize * 1.4);
            ys[f] = upperFocus ? Math.min(height * 0.45, linesBefore * (row * otherScale + lineSpacing))
                               : focusY - hs[f] / 2;
            for (let j = f + 1; j < n; ++j)
                ys[j] = ys[j - 1] + hs[j - 1] + (hs[j - 1] > 0 ? lineSpacing : 0);
            for (let j = f - 1; j >= 0; --j)
                ys[j] = ys[j + 1] - hs[j] - (hs[j] > 0 ? lineSpacing : 0);
        }
        animated = !instant && moveDur > 0;
        layoutS = ss;
        layoutY = ys;
        animated = true;
    }
    onItemsChanged: { placed = false; relayoutSoon(); }
    // Resized: the lines are put in place at once (no glide for something that isn't the song).
    onWidthChanged: { placed = false; relayoutSoon(); }
    onHeightChanged: { placed = false; relayoutSoon(); }
    onOneLineChanged: relayoutSoon()
    onLineSpacingChanged: relayoutSoon()
    onOtherScaleChanged: relayoutSoon()
    onUpperFocusChanged: relayoutSoon()
    Component.onCompleted: relayoutSoon()

    // ---- how far the light is, as a letter position in the line (fractions = part of a letter) ----
    function litPosition(e, t, len) {
        if (!e || e.start < 0 || t < e.start || !len)
            return 0;
        if (t >= e.sweepEnd)
            return len;
        if (highlight === "line")
            return len;
        let words = e.words || [];
        const timed = words.length > 0;
        if (highlight === "word" && !timed)
            words = estimatedWords(e);
        if ((highlight === "auto" && timed) || highlight === "word") {
            let at = 0;
            for (let k = 0; k < words.length; ++k) {
                const w = words[k];
                if (t < w.s)
                    break;
                // Word by word: each lights up quickly when its time comes.
                const dur = highlight === "word" ? Math.min(140, Math.max(1, w.e - w.s)) : Math.max(1, w.e - w.s);
                at = w.i + w.n * Math.max(0, Math.min(1, (t - w.s) / dur));
            }
            return at;
        }
        return len * Math.max(0, Math.min(1, (t - e.start) / Math.max(1, e.sweepEnd - e.start)));
    }
    // Words of a line without word timing, each getting time for its letters.
    function estimatedWords(e) {
        const out = [], re = /\S+/g, text = String(e.text);
        let m, total = 0;
        while ((m = re.exec(text)) !== null)
            total += m[0].length + 1;
        let at = e.start;
        re.lastIndex = 0;
        while ((m = re.exec(text)) !== null) {
            const len = (e.sweepEnd - e.start) * (m[0].length + 1) / Math.max(1, total);
            out.push({ s: at, e: at + len, i: m.index, n: m[0].length });
            at += len;
        }
        return out;
    }

    // ---- the scrolling view ----
    Item {
        id: view
        anchors.fill: parent
        visible: root.showing && (!root.oneLine || root.plain)
        // A seek: the lines are put in place at once and the whole view comes back in softly.
        NumberAnimation { id: stackFade; target: view; property: "opacity"; from: 0.4; to: 1; duration: 150; easing.type: Easing.OutCubic }
        // Lines fade out toward the edges of the box instead of being cut.
        readonly property bool faded: root.canShade && !!root.raw("fadeEdges")
        // Lyrics without timing are one long list going by: without the fade, the box cuts it.
        clip: !faded && (root.plain || !root.canShade)
        layer.enabled: faded && visible
        layer.textureSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
        layer.effect: ShaderEffect {
            readonly property var maskSource: edgeMask.layer.enabled ? edgeMask : null
            fragmentShader: "qrc:/shaders/alphamask.frag.qsb"
        }
        Item {
            id: content
            width: parent.width
            height: parent.height
            y: root.plain ? -root.plainOffset : 0
            // Only the lines on screen and two more each way are made: a song with hundreds of
            // lines changes as fast as a short one. A line is made two lines before it comes into
            // view, and stays the same object for as long as it is in view.
            Repeater {
                id: rep
                model: root.showing && (!root.oneLine || root.plain) ? root.items.length : 0
                Loader {
                    id: holder
                    required property int index
                    active: root.near(index)
                    sourceComponent: LyricLine { index: holder.index; lyr: root }
                    onLoaded: root.relayoutSoon()
                }
            }
        }
    }
    Rectangle {
        id: edgeMask
        visible: false
        width: view.width
        height: view.height
        readonly property real fade: Math.min(height * 0.2, root.mainSize * 1.1) / Math.max(1, height)
        readonly property real bottomFade: root.p.fadeBottom > 0 ? Math.min(0.5, root.p.fadeBottom / Math.max(1, height)) : fade
        layer.enabled: view.layer.enabled
        layer.textureSize: Qt.size(2, Math.max(16, Math.ceil(height * root.texScale)))
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: edgeMask.fade; color: "white" }
            GradientStop { position: 1 - edgeMask.bottomFade; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    // ---- only the line being sung: a text element with its transitions ----
    readonly property var focusItem: items[focusIndex]
    readonly property string currentLine: !showing ? "" : waiting || !focusItem || focusItem.gap ? "♪" : String(focusItem.text) || "♪"
    readonly property real mainH: Math.ceil(mainSize * 1.4)
    // A long line can go on over the next rows of the box (a speech bubble, two-row subtitles).
    readonly property bool oneWrap: oneLine && overflowMode === "wrap"

    function line(text, size, color, transition) {
        return { type: "text", props: {
            text: text.replace(/\{/g, "{​"), // a line is never a {token}
            font: raw("font"), size: size, color: color, weight: raw("weight"), italic: raw("italic"),
            uppercase: raw("uppercase"), spacing: raw("spacing"),
            align: raw("align"), overflow: overflowMode === "wrap" && !oneLine ? "shrink" : overflowMode, transition: transition,
            transitionTime: raw("transitionTime"), outline: raw("outline"), outlineColor: raw("outlineColor")
        } };
    }

    component Line: TextElement {
        width: root.width
        now: root.now
        assets: root.assets
        editMode: root.editMode
        live: root.live
        pixelScale: root.pixelScale
        steady: root.steady
        preview: root.preview
    }

    // The highlighter behind the line being sung (under the words).
    readonly property real markPad: Math.max(1, Math.round(mainSize * 0.14))
    readonly property bool oneLit: oneLine && !plain && oneLineLit > 0 && !current.moving
    Item {
        visible: root.oneLit && root.marker && !root.oneWrap
        x: root.textLeft - root.markPad
        y: current.y + current.height / 2 - root.mainSize * 0.24
        width: current.textWidth * root.oneLineLit + 2 * root.markPad
        height: root.mainSize * 0.62
        Rectangle { anchors.fill: parent; radius: Math.min(3, height / 4); color: root.litColor }
    }
    Repeater { // (wrapped: one band per row, the rows before the sung one whole)
        model: root.oneLit && root.marker && root.oneWrap ? root.oneRows.length : 0
        Rectangle {
            required property int index
            readonly property var r: root.oneRows[index]
            x: r.x0 - root.markPad
            y: root.oneTop + r.y + r.h * 0.24
            width: Math.max(0, root.oneEdge(index) - r.x0) + (root.oneEdge(index) > r.x0 ? 2 * root.markPad : 0)
            height: r.h * 0.66
            radius: Math.min(3, height / 4)
            color: root.litColor
        }
    }

    Line {
        id: current
        visible: root.oneLine && !root.plain
        y: root.oneWrap ? 0 : Math.round((root.height - root.mainH) / 2)
        height: root.oneWrap ? root.height : root.mainH
        el: root.line(visible ? root.currentLine : "", root.mainSize, root.raw("color"), root.raw("transition"))
    }
    readonly property real oneLineLit: !oneLine || !focusItem || waiting || highlight === "none" || focusItem.gap ? 0
                                     : litPosition(focusItem, clock, String(focusItem.text).length) / Math.max(1, String(focusItem.text).length)
    readonly property real textLeft: {
        const free = Math.max(0, width - current.textWidth);
        return align === "center" ? free / 2 : align === "right" ? free : 0;
    }
    Item {
        visible: root.oneLit && !root.marker && !root.oneWrap
        y: current.y
        width: Math.max(0, root.textLeft + current.textWidth * root.oneLineLit)
        height: current.height
        clip: true
        Line {
            height: parent.height
            el: root.line(root.currentLine, root.mainSize, root.raw("karaokeColor"), "none")
        }
    }

    // Wrapped: where every letter of the line is (as LyricLine finds out), so the light goes along
    // the rows in order.
    TextEdit {
        id: oneMeasure
        visible: false
        readOnly: true
        textFormat: TextEdit.PlainText
        width: root.width
        text: root.oneWrap && root.highlight !== "none" ? (root.uppercase ? root.currentLine.toUpperCase() : root.currentLine) : ""
        font.family: root.fontFamily
        font.pixelSize: root.mainSize
        font.weight: root.fontWeight
        font.italic: root.italic
        font.letterSpacing: root.letterSpacing
        font.features: root.fontFeatures
        wrapMode: TextEdit.WordWrap
        horizontalAlignment: root.align === "left" ? TextEdit.AlignLeft : root.align === "right" ? TextEdit.AlignRight : TextEdit.AlignHCenter
        renderType: current.renderType // (measured as the line is drawn)
        onContentHeightChanged: root.measureOneSoon()
        onTextChanged: root.measureOneSoon()
        onWidthChanged: root.measureOneSoon()
    }
    property var oneXs: []
    property var oneRows: []
    readonly property real oneTop: Math.round((height - oneMeasure.contentHeight) / 2)
    property bool oneMeasurePending: false
    function measureOneSoon() {
        if (!oneMeasurePending) {
            oneMeasurePending = true;
            Qt.callLater(measureOneNow);
        }
    }
    function measureOneNow() {
        oneMeasurePending = false;
        const n = oneMeasure.text.length, X = new Array(n + 1), R = [];
        for (let i = 0; i <= n; ++i) {
            const r = oneMeasure.positionToRectangle(i);
            X[i] = r.x;
            const last = R.length ? R[R.length - 1] : null;
            if (!last || Math.abs(r.y - last.y) > 0.5) {
                if (last)
                    last.c1 = i;
                R.push({ y: r.y, h: r.height, c0: i, c1: n, x0: r.x, x1: r.x });
            }
        }
        for (let k = 0; k < R.length; ++k) {
            const v = R[k];
            const lastChar = Math.max(v.c0, v.c1 - 1);
            if (k === R.length - 1)
                v.x1 = X[n];
            else if (/\s/.test(oneMeasure.text[lastChar]))
                v.x1 = X[lastChar]; // a row ends after its last letter, not after the space that wraps it
            else
                v.x1 = X[lastChar] + Math.max(1, X[lastChar] - (lastChar > v.c0 ? X[lastChar - 1] : X[lastChar] - mainSize * 0.5));
            for (let i = v.c0; i < v.c1; ++i)
                v.x0 = Math.min(v.x0, X[i]);
            if (k < R.length - 1)
                v.h = R[k + 1].y - v.y;
        }
        oneXs = X;
        oneRows = n ? R : [];
    }
    // How far the light is on a row (an x), for the letters lit so far.
    function oneEdge(k) {
        const v = oneRows[k];
        if (!v)
            return 0;
        const pos = oneLineLit * oneMeasure.text.length;
        if (pos >= v.c1)
            return v.x1;
        if (pos <= v.c0)
            return v.x0;
        const i = Math.floor(pos);
        const a = oneXs[i], b = i + 1 < v.c1 ? oneXs[i + 1] : v.x1;
        return Math.min(v.x1, a + Math.max(0, b - a) * (pos - i));
    }
    Item { // the lit copy, cut row by row
        visible: root.oneLit && !root.marker && root.oneWrap && root.oneRows.length > 0
        width: root.width
        height: root.height
        layer.enabled: visible
        layer.textureSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
        layer.effect: ShaderEffect {
            readonly property var maskSource: oneMask.layer.enabled ? oneMask : null
            fragmentShader: "qrc:/shaders/alphamask.frag.qsb"
        }
        Line {
            height: root.height
            el: { const l = root.line(root.currentLine, root.mainSize, root.raw("karaokeColor"), "none"); return l; }
        }
    }
    Item {
        id: oneMask
        visible: false
        width: root.width
        height: root.height
        layer.enabled: root.oneWrap && root.highlight !== "none" && !root.marker
        layer.textureSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
        Repeater {
            model: root.oneRows.length
            Rectangle {
                required property int index
                readonly property var r: root.oneRows[index]
                x: r.x0 - 2
                y: root.oneTop + r.y
                width: Math.max(0, root.oneEdge(index) - r.x0 + (root.oneEdge(index) >= r.x1 ? 4 : 2))
                height: r.h
                color: "white"
            }
        }
    }

    Line { // lyrics are off
        visible: root.offHint
        opacity: 0.8 // (in the dimmer color of the lines around)
        y: Math.round((root.height - height) / 2)
        height: Math.ceil(Math.max(9, Math.min(root.mainSize * 0.7, 16)) * 1.4)
        el: { const l = root.line("♪ " + qsTr("Turn on lyrics in Settings"), Math.max(9, Math.min(root.mainSize * 0.7, 16)), root.raw("otherColor"), "none");
              l.props.overflow = "shrink"; return l; }
    }

    Text { // the editor's hint
        visible: root.hint !== ""
        anchors.fill: parent
        anchors.margins: 4
        text: root.hint
        color: "#ccffffff"
        style: Text.Outline
        styleColor: "#80000000"
        font.pixelSize: Math.max(10, Math.min(14, root.height / 5))
        font.italic: true
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
