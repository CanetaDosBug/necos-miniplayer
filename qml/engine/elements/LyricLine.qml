import QtQuick
import QtQuick.Effects

// One line of the lyrics in the scrolling view (LyricsElement): it keeps its place in the song the
// whole time it is on screen, and moves, grows and shrinks as the song goes. It is laid out once,
// at the size of the line being sung, and shrinks by scaling (so it never re-wraps on the way).
//
// The sung part lights up glyph by glyph, wrapped lines included: a hidden copy of the text tells
// where every letter is, and the lit copy is cut by a mask with a soft edge.
Item {
    id: line

    required property int index
    required property var lyr // the LyricsElement
    readonly property var item: lyr.items[index] || ({ text: "", start: -1, end: -1, sweepEnd: -1, words: [], gap: false })
    readonly property bool isGap: !!item.gap
    readonly property string text: isGap ? "" : String(item.text || "")

    // Where it is in the song: 0 = the line being sung, -1 the one before, 1 the next…
    readonly property int d: index - lyr.focusIndex
    readonly property bool current: d === 0 && !lyr.waiting && !lyr.plain
    // The same, in lines (breaks in between don't count).
    readonly property int dl: lyr.lineDistance(index)
    readonly property bool inWindow: dl >= -lyr.linesBefore && dl <= lyr.linesAfter

    // ---- size: wrapped at the box width (or shrunk / cut, as the player asks) ----
    readonly property string overflow: lyr.overflowMode
    readonly property real fit: overflow === "shrink" && !isGap ? Math.min(1, lyr.width / Math.max(1, base.implicitWidth)) : 1
    readonly property real layoutH: isGap ? Math.ceil(lyr.mainSize * 1.1) : Math.max(1, Math.ceil(base.contentHeight)) * fit
    // One row of this line (as laid out): the view keeps room for whole rows above the line sung.
    readonly property real rowH: isGap || base.lineCount < 1 ? Math.ceil(lyr.mainSize * 1.4) : base.contentHeight / base.lineCount * fit
    onLayoutHChanged: lyr.relayoutSoon()
    width: lyr.width / fit
    height: isGap ? layoutH : Math.max(1, Math.ceil(base.contentHeight))
    // The scale grows and shrinks from the side the text sticks to.
    transformOrigin: lyr.align === "left" ? Item.TopLeft : lyr.align === "right" ? Item.TopRight : Item.Top
    x: (lyr.width - width) * (lyr.align === "left" ? 0 : lyr.align === "right" ? 1 : 0.5)

    // ---- where it goes (the view decides; the move is smooth and can change direction mid-way) ----
    readonly property real targetY: lyr.layoutY[index] !== undefined ? lyr.layoutY[index] : 0
    readonly property real targetScale: (lyr.layoutS[index] !== undefined ? lyr.layoutS[index] : lyr.otherScale) * fit
    readonly property real targetOpacity: {
        if (lyr.plain)
            return 1;
        if (isGap)
            return d === 0 && !lyr.waiting ? 1 : 0;
        if (d === 0)
            return lyr.waiting ? 0.55 : 1;
        return inWindow ? Math.pow(1 - lyr.distanceDim, Math.abs(dl) - 1) : 0;
    }
    // Lines further down start a little later: the list ripples instead of moving as one block.
    readonly property int delay: lyr.stagger ? Math.min(35 * Math.max(0, d * lyr.direction), lyr.moveDur * 0.35) : 0
    y: targetY
    scale: targetScale
    opacity: targetOpacity
    visible: opacity > 0.003
    Behavior on y {
        enabled: lyr.animated
        SequentialAnimation {
            PauseAnimation { duration: line.delay }
            NumberAnimation { duration: lyr.moveDur; easing.type: lyr.easingType; easing.bezierCurve: lyr.bezier; easing.overshoot: 1.15 }
        }
    }
    Behavior on scale {
        enabled: lyr.animated
        SequentialAnimation {
            PauseAnimation { duration: line.delay }
            NumberAnimation { duration: lyr.moveDur; easing.type: Easing.BezierSpline; easing.bezierCurve: lyr.smoothCurve }
        }
    }
    Behavior on opacity {
        enabled: lyr.animated
        NumberAnimation { duration: Math.max(1, lyr.moveDur); easing.type: Easing.BezierSpline; easing.bezierCurve: lyr.smoothCurve }
    }

    // Lines away from the one being sung can be softly out of focus.
    readonly property real blur: lyr.distanceBlur > 0 && !current && !lyr.plain ? lyr.distanceBlur * Math.min(1, Math.max(0.5, Math.abs(dl) / 2)) : 0
    layer.enabled: lyr.canShade && blur > 0.01 && visible
    layer.textureSize: Qt.size(Math.ceil(width * lyr.texScale), Math.ceil(height * lyr.texScale))
    layer.effect: MultiEffect { blurEnabled: true; blur: line.blur; blurMax: 16 }

    // ---- colors: sung lines, the one being sung, the ones to come ----
    property color baseColor: lyr.plain || d > 0 || (d === 0 && lyr.waiting) ? lyr.otherColor : d === 0 ? lyr.mainColor : lyr.pastColor
    Behavior on baseColor { enabled: lyr.animated; ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }

    // ---- the light ----
    // Only the lines next to the one being sung follow the clock; the others are done (or not yet).
    readonly property real clock: Math.abs(d) <= 1 ? lyr.clock : d < 0 ? 1e15 : -1e15
    readonly property bool lights: !isGap && !lyr.plain && lyr.highlight !== "none" && text !== "" && item.start >= 0
    readonly property real litPos: lights ? lyr.litPosition(item, clock, text.length) : 0
    readonly property bool done: litPos >= text.length
    readonly property bool partial: litPos > 0 && !done
    // Part of the line lit, but where the letters are isn't known yet (just laid out): nothing is
    // lit until the mask can cut it, instead of the whole line flashing for a frame.
    readonly property bool cuttable: !partial || mask.layer.enabled
    // A sung line goes back to the sung color once it has moved up (a highlighter mark stays,
    // like on paper).
    readonly property bool marker: lyr.marker
    readonly property real litTarget: !lights || litPos <= 0 ? 0 : d < 0 && clock >= item.sweepEnd && !marker ? 0 : 1
    property real litOpacity: litTarget
    Behavior on litOpacity { enabled: lyr.animated; NumberAnimation { duration: lyr.highlight === "line" ? 160 : 300; easing.type: Easing.OutCubic } }

    // The highlighter: a band of the sung color behind the words, swept like the light.
    readonly property real markPad: Math.max(1, Math.round(lyr.mainSize * 0.14))
    Item {
        id: markBox
        width: line.width
        height: line.height
        visible: line.marker && line.lights && line.litPos > 0 && line.litOpacity > 0.003 && !line.isGap && line.cuttable
        opacity: line.litOpacity
        layer.enabled: visible && line.partial && mask.layer.enabled
        layer.textureSize: litBox.layer.textureSize
        layer.effect: ShaderEffect {
            // (a texture only once the mask has one: an effect that took the mask before it had
            // its layer never sees it get one, and shows the line uncut)
            readonly property var maskSource: mask.layer.enabled ? mask : null
            fragmentShader: "qrc:/shaders/alphamask.frag.qsb"
        }
        Repeater {
            model: line.marker ? line.vlines.length : 0
            Rectangle {
                required property int index
                readonly property var v: line.vlines[index] || ({ y: 0, h: 0, x0: 0, x1: 0 })
                readonly property real rowH: index < line.vlines.length - 1 ? v.h : Math.max(v.h, line.height - v.y)
                x: v.x0 - line.markPad
                width: v.x1 - v.x0 + 2 * line.markPad
                // From about the middle of the small letters to just under the line they sit on.
                y: v.y + rowH * 0.24
                height: rowH * 0.66
                radius: Math.min(3, height / 4)
                color: line.lyr.litColor
            }
        }
    }

    Text {
        id: base
        visible: !line.isGap
        color: line.baseColor
        width: line.width
        text: line.text
        textFormat: Text.PlainText
        font.family: line.lyr.fontFamily
        font.pixelSize: line.lyr.mainSize
        font.weight: line.lyr.fontWeight
        font.italic: line.lyr.italic
        font.letterSpacing: line.lyr.letterSpacing
        font.capitalization: line.lyr.uppercase ? Font.AllUppercase : Font.MixedCase
        font.features: line.lyr.fontFeatures
        wrapMode: line.overflow === "wrap" ? Text.Wrap : Text.NoWrap
        elide: line.overflow === "elide" ? Text.ElideRight : Text.ElideNone
        maximumLineCount: line.overflow === "wrap" ? 100 : 1
        horizontalAlignment: line.lyr.align === "left" ? Text.AlignLeft : line.lyr.align === "right" ? Text.AlignRight : Text.AlignHCenter
        style: line.lyr.outlineStyle
        styleColor: line.lyr.outlineColor
        // Scaled and moving all the time: distance-field glyphs stay crisp at every size. (Not
        // Text.CurveRendering: lines that keep moving, scaling and changing color with it made the
        // app grow by about a megabyte a second, in GPU buffers that were never given back.)
        renderType: Text.QtRendering
    }

    // Where every letter is (TextEdit can tell, Text can't): same font, width and wrapping.
    TextEdit {
        id: measure
        visible: false
        readOnly: true
        textFormat: TextEdit.PlainText
        width: base.width
        // (only the lines next to the one being sung light up letter by letter; a highlighter
        // mark stays on the lines sung before)
        text: line.lights && (Math.abs(line.d) <= 1 || line.marker) ? base.text : ""
        font: base.font
        wrapMode: base.wrapMode === Text.Wrap ? TextEdit.Wrap : TextEdit.NoWrap
        horizontalAlignment: base.horizontalAlignment
        renderType: base.renderType
        onContentHeightChanged: line.measureSoon()
        onContentWidthChanged: line.measureSoon()
        onTextChanged: line.measureSoon()
        onWidthChanged: line.measureSoon()
    }
    // Per letter: its x and its visual line; per visual line: top, height, letters and x span.
    property var xs: []
    property var lineOf: []
    property var vlines: []
    property bool measurePending: false
    function measureSoon() {
        if (!measurePending) {
            measurePending = true;
            Qt.callLater(measureNow);
        }
    }
    function measureNow() {
        measurePending = false;
        const n = measure.text.length;
        if (!n) {
            xs = []; lineOf = []; vlines = [];
            return;
        }
        const X = new Array(n + 1), L = new Array(n + 1), V = [];
        for (let i = 0; i <= n; ++i) {
            const r = measure.positionToRectangle(i);
            X[i] = r.x;
            const last = V.length ? V[V.length - 1] : null;
            if (!last || Math.abs(r.y - last.y) > 0.5) {
                if (last)
                    last.c1 = i;
                V.push({ y: r.y, h: r.height, c0: i, c1: n, x0: r.x, x1: r.x });
            }
            L[i] = V.length - 1;
        }
        // Each visual line ends after its last letter (a trailing space marks where the words end).
        for (let k = 0; k < V.length; ++k) {
            const v = V[k];
            const lastChar = Math.max(v.c0, v.c1 - 1);
            if (k === V.length - 1)
                v.x1 = X[n];
            else if (/\s/.test(measure.text[lastChar]))
                v.x1 = X[lastChar];
            else
                v.x1 = X[lastChar] + Math.max(1, X[lastChar] - (lastChar > v.c0 ? X[lastChar - 1] : X[lastChar] - lyr.mainSize * 0.5));
            for (let i = v.c0; i < v.c1; ++i)
                v.x0 = Math.min(v.x0, X[i]);
            if (overflow === "elide")
                v.x1 = Math.min(v.x1, v.x0 + base.contentWidth);
            if (k < V.length - 1)
                v.h = V[k + 1].y - v.y; // no gap between them: the mask covers the whole line
        }
        xs = X; lineOf = L; vlines = V;
    }

    // The lit edge, as an x on its visual line, for a (fractional) letter position.
    function edgeOn(k, pos) {
        const v = vlines[k];
        if (!v)
            return 0;
        if (pos >= v.c1)
            return v.x1;
        const i = Math.max(v.c0, Math.min(v.c1 - 1, Math.floor(pos)));
        const a = xs[i], b = i + 1 < v.c1 ? xs[i + 1] : v.x1;
        return a + (b - a) * Math.max(0, Math.min(1, pos - i));
    }
    readonly property real feather: Math.max(0.5, lyr.mainSize * lyr.sweepSoftness)
    readonly property int litLine: {
        if (!vlines.length || litPos <= 0)
            return -1;
        if (litPos >= text.length)
            return vlines.length;
        return lineOf[Math.min(lineOf.length - 1, Math.floor(litPos))];
    }

    Item {
        id: litBox
        width: line.width
        height: line.height
        visible: !line.marker && line.lights && line.litPos > 0 && line.litOpacity > 0.003 && !line.isGap && line.cuttable
        opacity: line.litOpacity
        layer.enabled: visible && line.partial && mask.layer.enabled
        layer.textureSize: Qt.size(Math.ceil(width * line.lyr.texScale * line.scale), Math.ceil(height * line.lyr.texScale * line.scale))
        layer.effect: ShaderEffect {
            // (a texture only once the mask has one: an effect that took the mask before it had
            // its layer never sees it get one, and shows the line uncut)
            readonly property var maskSource: mask.layer.enabled ? mask : null
            fragmentShader: "qrc:/shaders/alphamask.frag.qsb"
        }
        Text { // the same text as `base`, in the sung color
            id: lit
            color: line.lyr.litColor
            width: base.width
            text: base.text
            textFormat: base.textFormat
            font: base.font
            wrapMode: base.wrapMode
            elide: base.elide
            maximumLineCount: base.maximumLineCount
            horizontalAlignment: base.horizontalAlignment
            style: base.style
            styleColor: base.styleColor
            renderType: base.renderType
            layer.enabled: line.lyr.canShade && line.lyr.glow > 0.01
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: line.lyr.litColor
                shadowBlur: 0.6
                shadowScale: 1.02
                shadowOpacity: line.lyr.glow
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
                autoPaddingEnabled: true
            }
        }
    }
    // The mask: lines sung so far fully, the line being sung up to a soft edge.
    Item {
        id: mask
        visible: false
        width: line.width
        height: line.height
        // Ready before the lit copy needs it (the effect takes its texture when it is created):
        // the lines next to the one being sung keep one.
        layer.enabled: line.lyr.canShade && line.lights && Math.abs(line.d) <= 1 && line.vlines.length > 0
        layer.textureSize: litBox.layer.textureSize
        Repeater {
            model: line.vlines.length
            Rectangle {
                required property int index
                readonly property var v: line.vlines[index] || ({ y: 0, h: 0, x0: 0, x1: 0, c0: 0, c1: 0 })
                readonly property bool whole: index < line.litLine
                readonly property bool here: index === line.litLine
                // The soft edge enters before the first letter and leaves after the last, so
                // nothing is lit at 0 and everything is at 100%.
                readonly property real raw: here ? line.edgeOn(index, line.litPos) : v.x0
                readonly property real span: Math.max(1, v.x1 - v.x0)
                // The edge sharpens toward the end of the line: the last letter is fully lit when
                // its time is up, not half.
                readonly property real soft: Math.min(line.feather, Math.max(0.5, (v.x1 - raw) * 1.5))
                readonly property real edge: v.x0 - soft / 2 + (raw - v.x0) / span * (span + soft)
                readonly property real reach: line.marker ? Math.max(line.feather, line.markPad) : line.feather
                x: v.x0 - reach
                y: index === 0 ? 0 : v.y
                height: index === line.vlines.length - 1 ? line.height - y : v.y + v.h - y
                width: whole ? span + 2 * reach : here ? Math.max(0, edge + soft / 2 - x) : 0
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: whole ? 1 : Math.max(0, Math.min(1, (edge - soft / 2 - x) / Math.max(1, width))); color: "white" }
                    GradientStop { position: 1; color: whole ? "white" : "transparent" }
                }
            }
        }
    }

    // ---- a long break: three dots fill up one after the other, breathing gently ----
    readonly property real gapFill: isGap ? Math.max(0, Math.min(1, (lyr.clock - item.start) / Math.max(1, item.sweepEnd - item.start))) : 0
    readonly property real gapLeave: isGap ? Math.max(0, Math.min(1, (lyr.clock - item.sweepEnd) / 400)) : 0
    readonly property real breath: isGap && current ? Math.sin(lyr.clock / 1600 * 2 * Math.PI) : 0
    Row {
        id: dots
        visible: line.isGap && line.lyr.gapIndicator === "dots"
        readonly property real dot: Math.max(4, Math.round(line.lyr.mainSize * 0.34))
        spacing: Math.round(dot * 0.7)
        anchors.verticalCenter: parent.verticalCenter
        x: line.lyr.align === "left" ? 0 : line.lyr.align === "right" ? line.width - width : (line.width - width) / 2
        opacity: 1 - line.gapLeave
        scale: (1 + 0.05 * line.breath) * (1 - 0.3 * line.gapLeave)
        transformOrigin: line.lyr.align === "left" ? Item.Left : line.lyr.align === "right" ? Item.Right : Item.Center
        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property real f: Math.max(0, Math.min(1, line.gapFill * 3 - index))
                width: dots.dot
                height: dots.dot
                radius: dots.dot / 2
                color: line.lyr.mainColor
                opacity: 0.28 + 0.72 * f
                scale: 0.8 + 0.2 * f
            }
        }
    }
    Text {
        visible: line.isGap && line.lyr.gapIndicator === "note"
        anchors.verticalCenter: parent.verticalCenter
        width: line.width
        text: "♪"
        color: line.lyr.mainColor
        font.pixelSize: line.lyr.mainSize
        horizontalAlignment: base.horizontalAlignment
        renderType: Text.QtRendering // (as the lines, see `base`)
        opacity: (0.45 + 0.55 * line.gapFill) * (1 - line.gapLeave)
        scale: (1 + 0.06 * line.breath) * (1 - 0.3 * line.gapLeave)
    }
}
