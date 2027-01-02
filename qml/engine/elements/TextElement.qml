import QtQuick
import QtQuick.Effects
import "Schema.js" as Schema

ElementBase {
    id: root

    readonly property string overflowMode: v("overflow")
    readonly property string fontRef: raw("font")
    readonly property bool fontIsAsset: String(fontRef).startsWith("asset:")
    // ("" = the app font, bundled Adwaita Sans.) The line and the hidden copy that works out its size
    // both take their face from here: from one another, the size would come round while it is measured.
    readonly property string fontFamily: fontIsAsset ? (String(fontFile) && fontLoader.status === FontLoader.Ready ? fontLoader.font.family : appFont.font.family)
                                                     : (fontRef || appFont.font.family)
    readonly property url fontFile: fontIsAsset ? assetUrl(fontRef) : ""
    onFontFileChanged: if (String(fontFile)) fontLoader.source = fontFile // (emptied, it would look for a font with no name)
    readonly property var fontFeatures: fixedPitch ? (tabularDigits ? { "tnum": 1, "liga": 0, "calt": 0 } : { "liga": 0, "calt": 0 })
                                                   : tabularDigits ? { "tnum": 1 } : ({})
    readonly property var fontAxes: axes(v("weight"), v("italic"))
    readonly property string str: {
        const s = root.now ? root.now.format(raw("text")) : raw("text");
        return v("uppercase") ? s.toUpperCase() : s;
    }
    // Tabular figures: on for clocks ({position}, {time}…) unless the player says otherwise.
    readonly property bool tabularDigits: Schema.tabularDigits({ tabular: p.tabular, text: raw("text") })
    property bool hovered: false
    // Only the hidden copy decides whether to scroll. The visible line no longer elides
    // on hover, so testing its own truncation would keep switching the layout back.
    readonly property bool reveal: hovered && moves && !!fitted && fitted.truncated
    readonly property real naturalWidth: label.implicitWidth
    // (half a pixel over is not too long: at 150 %, what fits exactly comes out a hair wider)
    readonly property bool scrolling: reveal || (overflowMode === "marquee" && naturalWidth > width + 0.5)
    // "Wrap and shrink to fit": the size is worked out on a hidden copy of the whole text (see
    // `fitter`), so a title doesn't change size while it types itself in.
    readonly property bool fitting: overflowMode === "fit"
    readonly property var fitted: fitter.item
    readonly property real fullSize: Math.max(1, Math.min(400, v("size")))
    readonly property real minSize: Math.max(1, Math.min(fullSize, v("minSize")))
    readonly property int renderType: label.renderType
    readonly property real fontSize: label.fontInfo.pixelSize
    // How wide the text really is (lyrics light up exactly that much).
    readonly property real textWidth: Math.min(label.contentWidth, scrolling ? naturalWidth : width)
    // A scrolling title fades out where the box cuts it, instead of slicing a letter in half.
    readonly property real fadeSize: steps ? 0 : Math.min(12, width / 6)
    readonly property real fadeLeft: scrolling ? Math.min(fadeSize, Math.max(0, -label.x)) : 0
    readonly property real fadeRight: scrolling ? Math.min(fadeSize, Math.max(0, label.x + naturalWidth - width)) : 0
    // Keep a fraction, so resizing a frozen marquee can't strand it beyond the end.
    // An unset horizontal alignment lets Qt pick the leading edge from the text itself.
    property real scrollPosition: 0
    readonly property real travelWidth: scrolling ? Math.max(0, naturalWidth - laneWidth) : 0
    readonly property real offset: {
        const at = travelWidth * (label.horizontalAlignment === Text.AlignRight ? scrollPosition - 1 : -scrollPosition);
        return steps ? Math.round(at / cell) * cell : at;
    }
    // A display has no half letters: in a face made like one, a long title goes by letter after
    // letter, and is cut between two of them (as long as all its letters are of that width: those
    // of another alphabet may not be).
    readonly property bool display: /vt323|press start|pixel|bedstead|departure/i.test(fontFamily)
    readonly property real cell: display && letters.font ? letters.advanceWidth("0") : 0
    readonly property bool steps: scrolling && cell > 1 && width > cell * 2
                                  && Math.abs(naturalWidth - cell * label.text.length) < cell / 2
    readonly property real laneWidth: steps ? Math.floor(width / cell + 0.1) * cell : width
    FontMetrics { id: letters; font: label.font }
    // Monospaced, pixel and segment faces keep one letter per cell: no "fi" ligature in "lofi".
    readonly property bool fixedPitch: /mono|vt323|press start|dseg|pixel|bedstead/i.test(fontFamily)

    // ---- song change: the old line leaves first, then the new one comes in ----
    // (two lines never sit on top of each other: the new one starts once the old one is gone)
    // Texts with a clock in them ({position}, {time}…) change every second: they just switch.
    // Letter by letter only where that looks like the text itself. The whole line slides in instead
    // when it has several rows, is very long, or its letters join, run from right to left or are made
    // of parts (emoji, loose accents).
    readonly property string transition: {
        const kind = v("transition");
        if (kind === "wave" && (fitting || overflowMode === "wrap" || /[\u0590-\u109f\u1780-\u18af\ufb1d-\ufdff\ufe70-\ufefc]/.test(str)))
            return "slide";
        if ((kind === "wave" || kind === "typewriter" || kind === "scramble")
                && (str.length > 256 || /[\u0300-\u036f\ud800-\udfff]/.test(str)))
            return "slide";
        return kind;
    }
    readonly property bool transitionable: !/\{(position|remaining|time|date|volume|status)\}/.test(String(raw("text")))
    property string curStr: ""
    property string leavingStr: ""
    property real enterT: 1
    readonly property bool moving: enter.running
    NumberAnimation {
        id: enter
        target: root
        property: "enterT"
        from: 0
        to: 1
        duration: Math.max(80, root.v("transitionTime"))
        onFinished: root.leavingStr = ""
    }

    // The first text counts as "the previous one" for the first song change (no change signal
    // comes for the value a text starts with).
    Component.onCompleted: {
        AppInfo.smoothInGray(label);
        curStr = str;
        Qt.callLater(rest);
    }

    onScrollingChanged: if (!scrolling) scrollPosition = 0
    // Shown again (under the mouse, with the lyrics…): a long title starts from its beginning.
    onVisibleChanged: if (visible) scrollPosition = 0

    onStrChanged: {
        scrollPosition = 0;
        if (scroll.running) {
            scroll.restart();
            Qt.callLater(rest);
        }
        const old = curStr;
        curStr = str;
        // Captured right here, before anything is drawn: the new line never flashes in first.
        if (transition !== "none" && transitionable && !editMode && !preview && !(now && now.reduceMotion) && old !== "" && old !== str) {
            leavingStr = old;
            enterT = 0;
            enter.restart();
        }
    }

    function easeOut(t) { return 1 - Math.pow(1 - t, 3); }
    function easeBack(t) { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2); }
    readonly property real tIn: moving ? enterT : 1
    readonly property bool letterByLetter: transition === "typewriter" || transition === "scramble" || transition === "wave"
    // (cut short with "…" or scrolling, a line doesn't wave either: it fades in whole)
    readonly property bool waves: transition === "wave" && (overflowMode === "shrink" || label.implicitWidth <= width)
    // The handoff: the old line has the first part of the time to leave (a short, soft exit), the
    // new one the rest. A flip turns the old line edge-on, then the new one round; letter-by-letter
    // lines clear the old one quickly and spend the time on the letters.
    readonly property real handoff: transition === "flip" ? 0.5 : letterByLetter ? 0.2 : 0.42
    readonly property real outT: !moving ? 1 : Math.min(1, tIn / handoff)
    readonly property real inT: !moving ? 1 : Math.max(0, Math.min(1, (tIn - handoff) / (1 - handoff)))
    readonly property real e: easeOut(inT)
    readonly property real eOut: easeOut(outT)
    readonly property real travel: Math.max(12, Math.min(36, height * 0.9))
    readonly property real sideTravel: Math.max(24, Math.min(80, width * 0.3))

    // The new line
    readonly property real inOpacity: !moving ? 1 : inT <= 0 ? 0 : letterByLetter && (transition !== "wave" || waves) ? 1 : transition === "flip" ? 1 : e
    readonly property real inX: !moving ? 0 : transition === "slideleft" ? (1 - e) * sideTravel : transition === "slideright" ? -(1 - e) * sideTravel : 0
    readonly property real inY: !moving ? 0 : transition === "slide" ? (1 - e) * travel : transition === "slidedown" ? -(1 - e) * travel
                                : transition === "bounce" ? (1 - easeBack(inT)) * travel : 0
    readonly property real inScale: !moving ? 1 : transition === "zoom" ? 0.55 + 0.45 * e : transition === "zoomout" ? 1.6 - 0.6 * e : 1
    readonly property real inFlip: !moving || transition !== "flip" ? 0 : -90 + e * 90
    readonly property real inBlur: moving && transition === "blur" ? 1 - e : 0
    // The old line: it moves only part of the way (exits are softer than entrances).
    readonly property real outOpacity: transition === "flip" ? (outT < 1 ? 1 : 0) : 1 - eOut
    readonly property real outX: transition === "slideleft" ? -eOut * sideTravel * 0.4 : transition === "slideright" ? eOut * sideTravel * 0.4 : 0
    readonly property real outY: transition === "slide" || transition === "bounce" ? -eOut * travel * 0.4 : transition === "slidedown" ? eOut * travel * 0.4 : 0
    readonly property real outScale: transition === "zoom" ? 1 + 0.3 * eOut : transition === "zoomout" ? 1 - 0.3 * eOut : 1
    readonly property real outFlip: transition === "flip" ? eOut * 90 : 0
    readonly property real outBlur: transition === "blur" ? eOut : 0

    // Typewriter and "decode": the new line builds up letter by letter.
    readonly property string shownStr: {
        if (!moving)
            return str;
        if (transition === "typewriter")
            return str.slice(0, Math.ceil(str.length * inT));
        if (transition === "scramble") {
            const glyphs = "#%&*+=?@ABCDEFGHJKLMNPQRSTUVWXYZ0123456789";
            const solved = Math.floor(str.length * inT), frame = Math.floor(inT * 28);
            let out = str.slice(0, solved);
            for (let i = solved; i < str.length; ++i)
                out += str[i] === " " ? " " : glyphs[Math.abs(Math.floor(Math.sin(i * 7.31 + frame * 3.77) * 997)) % glyphs.length];
            return out;
        }
        return str;
    }

    // Typing a text that wraps: the letters still to come take their room already (unseen), so a
    // word never jumps to the next row halfway through.
    readonly property bool typingRows: moving && transition === "typewriter" && !reveal && (overflowMode === "wrap" || fitting)
    function escaped(t) { return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br>"); }
    readonly property string typedRich: typingRows ? escaped(shownStr) + "<font color=\"#00000000\">" + escaped(str.slice(shownStr.length)) + "</font>" : ""

    TextMetrics { id: appFont } // its font is the app font (Qt.application.font is gone in Qt 6)

    // The largest size, from minSize to size, at which the wrapped text fits the box both ways.
    // Words stay whole; only one wider than the box even at the smallest size (a web address, a
    // title without spaces) breaks wherever it has to.
    Loader {
        id: fitter
        active: root.fitting
        sourceComponent: Text {
            visible: false
            width: root.width
            height: root.height
            text: root.str
            textFormat: Text.PlainText
            renderType: label.renderType
            font.family: root.fontFamily
            font.pixelSize: root.fullSize
            font.weight: Number(root.v("weight"))
            font.italic: root.v("italic")
            font.letterSpacing: root.v("spacing")
            font.features: root.fontFeatures
            font.variableAxes: root.fontAxes
            lineHeight: root.v("lineHeight")
            fontSizeMode: Text.Fit
            minimumPixelSize: root.minSize
            wrapMode: widest.contentWidth > root.width + 0.5 ? Text.Wrap : Text.WordWrap
            elide: Text.ElideRight
            Text {
                id: widest
                visible: false
                width: root.width
                text: root.str
                textFormat: Text.PlainText
                renderType: label.renderType
                font.family: root.fontFamily
                font.pixelSize: root.minSize
                font.weight: Number(root.v("weight"))
                font.italic: root.v("italic")
                font.letterSpacing: root.v("spacing")
                font.features: root.fontFeatures
                font.variableAxes: root.fontAxes
                wrapMode: Text.WordWrap
            }
        }
    }

    FontLoader { id: fontLoader }

    // Scrolling titles are clipped at the sides only: tall glyphs never get cut at the top/bottom.
    Item {
        id: lane
        x: !root.steps || root.v("align") === "left" ? 0 : Math.round((root.width - width) / (root.v("align") === "center" ? 2 : 1))
        y: -root.height
        width: root.laneWidth
        height: root.height * 3
        clip: root.scrolling
        opacity: root.inOpacity
        // (a scrolling line slides inside its lane: it comes in through the box's edge, not over it)
        transform: [
            Translate { x: root.scrolling ? 0 : root.inX; y: root.inY },
            Scale { origin.x: lane.width / 2; origin.y: lane.height / 2; xScale: root.inScale; yScale: root.inScale },
            Rotation { origin.x: lane.width / 2; origin.y: lane.height / 2; axis { x: 1; y: 0; z: 0 } angle: root.inFlip }
        ]
        // Layers only while needed: blurring in, or scrolling (the faded edges). Textures as sharp as
        // the screen shows them.
        // (not with the software renderer: it can't run the effects, and the text would vanish)
        layer.enabled: (root.inBlur > 0.01 || root.scrolling && !root.steps) && root.canShade
        layer.textureSize: Qt.size(Math.ceil(lane.width * root.texScale), Math.ceil(lane.height * root.texScale))
        layer.effect: root.inBlur > 0.01 ? blurEffect : fadeEffect
    Text {
        id: label
        x: root.scrolling ? root.offset + root.inX : 0
        y: root.height
        width: root.scrolling ? implicitWidth : root.width
        height: root.height
        text: root.typingRows ? root.typedRich : root.reveal ? root.shownStr.replace(/[\r\n]+/g, " ") : root.shownStr
        // Plain: a title with tags in it is shown as it is written, never read as markup (which
        // could even fetch a picture from the net).
        textFormat: root.typingRows ? Text.StyledText : Text.PlainText
        // While the letters wave in, they are drawn one by one below instead.
        visible: !(root.moving && root.waves)
        color: root.v("color")
        // Sharp text: hinted native glyphs when nothing transforms the element, otherwise
        // resolution-independent curves (zoom, rotation, scaling and animations stay smooth).
        renderType: root.steady ? Text.NativeRendering : Text.CurveRendering
        font.family: root.fontFamily
        font.pixelSize: root.fitted && !root.reveal ? root.fitted.fontInfo.pixelSize : root.fullSize
        font.weight: Number(root.v("weight"))
        font.italic: root.v("italic")
        font.letterSpacing: root.v("spacing")
        font.features: root.fontFeatures
        font.variableAxes: root.fontAxes
        style: root.v("outline") === "outline" ? Text.Outline : root.v("outline") === "raised" ? Text.Raised
             : root.v("outline") === "sunken" ? Text.Sunken : Text.Normal
        styleColor: root.v("outlineColor")
        verticalAlignment: root.v("valign") === "top" ? Text.AlignTop : root.v("valign") === "bottom" ? Text.AlignBottom : Text.AlignVCenter
        horizontalAlignment: root.scrolling ? undefined
            : root.v("align") === "center" ? Text.AlignHCenter
            : root.v("align") === "right" ? Text.AlignRight : Text.AlignLeft
        // Rows that don't fit the box end in "…" (a text that shrinks to fit: only when even its
        // smallest size is too big).
        elide: root.overflowMode === "elide" || root.overflowMode === "wrap" || (!root.reveal && root.fitted && root.fitted.truncated) ? Text.ElideRight : Text.ElideNone
        wrapMode: root.fitted && !root.reveal ? root.fitted.wrapMode : root.overflowMode === "wrap" ? Text.WordWrap : Text.NoWrap
        maximumLineCount: root.overflowMode === "wrap" || (root.fitting && !root.reveal) ? 100 : 1
        fontSizeMode: root.reveal ? Text.VerticalFit : root.overflowMode === "shrink" ? Text.HorizontalFit : Text.FixedSize
        minimumPixelSize: root.reveal ? 1 : 6
        lineHeight: root.v("lineHeight")
    }
    }

    Component {
        id: blurEffect
        MultiEffect { blurEnabled: true; blur: root.inBlur; blurMax: 24 }
    }
    Component {
        id: fadeEffect
        ShaderEffect {
            readonly property var maskSource: fadeMask
            fragmentShader: "qrc:/shaders/alphamask.frag.qsb"
            // The fade: opaque in the middle, clear at the edges the text runs past.
            Rectangle {
                id: fadeMask
                visible: false
                width: lane.width
                height: lane.height
                layer.enabled: true
                layer.textureSize: Qt.size(Math.max(16, Math.ceil(width * root.texScale)), 2)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.fadeLeft > 0.5 ? "transparent" : "white" }
                    GradientStop { position: root.fadeLeft / Math.max(1, root.width); color: "white" }
                    GradientStop { position: 1 - root.fadeRight / Math.max(1, root.width); color: "white" }
                    GradientStop { position: 1; color: root.fadeRight > 0.5 ? "transparent" : "white" }
                }
            }
        }
    }
    // Letters waving in, one after the other.
    Row {
        id: waveRow
        objectName: "wave"
        visible: root.moving && root.waves
        y: 0
        // A text that shrinks to fit waves in at the size it will settle at.
        readonly property real fitK: root.overflowMode === "shrink" ? Math.min(1, root.width / Math.max(1, childrenRect.width)) : 1
        scale: fitK
        transformOrigin: Item.Left
        x: root.v("align") === "center" ? (root.width - width * fitK) / 2 : root.v("align") === "right" ? root.width - width * fitK : 0
        height: root.height
        Repeater {
            model: waveRow.visible ? root.str.length : 0
            Text {
                required property int index
                readonly property real ti: Math.max(0, Math.min(1, root.inT * 1.7 - index / Math.max(1, root.str.length) * 0.7))
                text: root.str[index]
                textFormat: Text.PlainText
                height: root.height
                y: (1 - root.easeBack(ti)) * root.travel * 0.8
                opacity: Math.min(1, ti * 2.5)
                color: label.color
                renderType: Text.CurveRendering
                font: label.font
                style: label.style
                styleColor: label.styleColor
                verticalAlignment: label.verticalAlignment
            }
        }
    }

    // The previous song's line on its way out.
    Text {
        id: leaving
        visible: root.leavingStr !== "" && root.moving
        width: root.width
        height: root.height
        text: root.leavingStr
        textFormat: Text.PlainText
        opacity: root.outOpacity
        transform: [
            Translate { x: root.outX; y: root.outY },
            Scale { origin.x: leaving.width / 2; origin.y: leaving.height / 2; xScale: root.outScale; yScale: root.outScale },
            Rotation { origin.x: leaving.width / 2; origin.y: leaving.height / 2; axis { x: 1; y: 0; z: 0 } angle: root.outFlip }
        ]
        layer.enabled: root.canShade && root.outBlur > 0.01
        layer.effect: MultiEffect { blurEnabled: true; blur: root.outBlur; blurMax: 24 }
        color: label.color
        renderType: Text.CurveRendering
        font: root.fitted ? root.fitted.font : label.font // (fitted again, to the size it had)
        style: label.style
        styleColor: label.styleColor
        verticalAlignment: label.verticalAlignment
        horizontalAlignment: root.v("align") === "center" ? Text.AlignHCenter : root.v("align") === "right" ? Text.AlignRight : Text.AlignLeft
        // Leaves looking like it did: shrunk if it was shrunk, never cut when it wasn't.
        elide: root.overflowMode === "shrink" ? Text.ElideNone : Text.ElideRight
        fontSizeMode: root.fitting ? Text.Fit : label.fontSizeMode
        minimumPixelSize: root.fitting ? root.minSize : label.minimumPixelSize
        wrapMode: label.wrapMode
        maximumLineCount: label.maximumLineCount
        lineHeight: label.lineHeight
    }

    // Long titles scroll back and forth. Pausing keeps the spot, so nothing jumps on resume.
    // (set by hand: a `paused` binding is lost when the animation starts or restarts at rest, and
    // the player would scroll, and draw, forever)
    function rest() {
        if (scroll.running)
            scroll.paused = !live;
    }
    onLiveChanged: rest()
    SequentialAnimation {
        id: scroll
        running: root.scrolling && root.visible
        onRunningChanged: Qt.callLater(root.rest) // after Qt has finished starting it
        loops: Animation.Infinite
        PauseAnimation { duration: 2200 }
        NumberAnimation {
            target: root; property: "scrollPosition"
            to: 1
            duration: Math.max(800, root.steps ? root.travelWidth / root.cell * 200 : root.travelWidth * 32)
            easing.type: root.steps ? Easing.Linear : Easing.InOutSine
        }
        PauseAnimation { duration: 1600 }
        NumberAnimation { target: root; property: "scrollPosition"; to: 0; duration: root.steps ? 0 : 500; easing.type: Easing.InOutQuad }
    }
}
