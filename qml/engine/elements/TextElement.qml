import QtQuick

ElementBase {
    id: root

    readonly property string overflowMode: v("overflow")
    readonly property string fontRef: raw("font")
    readonly property bool fontIsAsset: String(fontRef).startsWith("asset:")
    readonly property string str: {
        const s = root.now ? root.now.format(raw("text")) : raw("text");
        return v("uppercase") ? s.toUpperCase() : s;
    }
    readonly property bool scrolling: overflowMode === "marquee" && label.implicitWidth > width + 1
    readonly property int renderType: label.renderType
    property real offset: 0

    onStrChanged: {
        offset = 0;
        if (scroll.running)
            scroll.restart();
        prevStr = curStr;
        curStr = str;
        changedAt = Date.now();
    }

    // ---- song change: the old line slides/fades out while the new one comes in ----
    readonly property string transition: v("transition")
    property string curStr: ""
    property string prevStr: ""
    property double changedAt: 0
    property string leavingStr: ""
    property real enterT: 1
    NumberAnimation {
        id: enter
        target: root
        property: "enterT"
        from: 0
        to: 1
        duration: 460
        easing.type: Easing.OutCubic
        onFinished: root.leavingStr = ""
    }
    function beginTransition() {
        // Only when this text really changed with the song (not a clock ticking).
        if (transition === "none" || editMode || preview || Date.now() - changedAt > 150 || prevStr === "" || prevStr === curStr)
            return;
        leavingStr = prevStr;
        enter.restart();
    }
    Connections {
        target: root.now
        function onTrackSerialChanged() { Qt.callLater(root.beginTransition); }
    }
    readonly property real enterOffset: transition === "slide" ? (1 - enterT) * Math.min(14, root.height * 0.6) : 0
    readonly property real enterScale: transition === "zoom" ? 0.92 + 0.08 * enterT : 1

    TextMetrics { id: appFont } // its font is the app font (Qt.application.font is gone in Qt 6)

    FontLoader {
        id: fontLoader
        source: root.fontIsAsset ? root.assetUrl(root.fontRef) : ""
    }

    // Scrolling titles are clipped at the sides only: tall glyphs never get cut at the top/bottom.
    Item {
        id: lane
        y: -root.height
        width: root.width
        height: root.height * 3
        clip: root.scrolling
        opacity: root.leavingStr !== "" ? root.enterT : 1
        transform: [
            Translate { y: root.enterOffset },
            Scale { origin.x: lane.width / 2; origin.y: lane.height / 2; xScale: root.enterScale; yScale: root.enterScale }
        ]
    Text {
        id: label
        x: root.scrolling ? Math.round(root.offset * 2) / 2 : 0
        y: root.height
        width: root.scrolling ? implicitWidth : root.width
        height: root.height
        text: root.str
        color: root.v("color")
        // Sharp text: hinted native glyphs when nothing transforms the element, otherwise
        // resolution-independent curves (zoom, rotation, scaling and animations stay smooth).
        renderType: root.steady ? Text.NativeRendering : Text.CurveRendering
        // "" = the app font (bundled Adwaita Sans)
        font.family: root.fontIsAsset ? (fontLoader.status === FontLoader.Ready ? fontLoader.font.family : appFont.font.family)
                                      : (root.fontRef || appFont.font.family)
        font.pixelSize: root.v("size")
        font.weight: Number(root.v("weight"))
        font.italic: root.v("italic")
        font.letterSpacing: root.v("spacing")
        style: root.v("outline") === "outline" ? Text.Outline : root.v("outline") === "raised" ? Text.Raised
             : root.v("outline") === "sunken" ? Text.Sunken : Text.Normal
        styleColor: root.v("outlineColor")
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: root.scrolling ? Text.AlignLeft
            : root.v("align") === "center" ? Text.AlignHCenter
            : root.v("align") === "right" ? Text.AlignRight : Text.AlignLeft
        elide: root.overflowMode === "elide" ? Text.ElideRight : Text.ElideNone
        wrapMode: root.overflowMode === "wrap" ? Text.WordWrap : Text.NoWrap
        maximumLineCount: root.overflowMode === "wrap" ? 100 : 1
        fontSizeMode: root.overflowMode === "shrink" ? Text.HorizontalFit : Text.FixedSize
        minimumPixelSize: 6
        lineHeight: root.v("lineHeight")
    }
    }

    // The previous song's line on its way out.
    Text {
        visible: root.leavingStr !== ""
        width: root.width
        height: root.height
        text: root.leavingStr
        opacity: 1 - root.enterT
        transform: Translate { y: root.transition === "slide" ? -root.enterT * Math.min(14, root.height * 0.6) : 0 }
        color: label.color
        renderType: Text.CurveRendering
        font: label.font
        style: label.style
        styleColor: label.styleColor
        verticalAlignment: label.verticalAlignment
        horizontalAlignment: root.v("align") === "center" ? Text.AlignHCenter : root.v("align") === "right" ? Text.AlignRight : Text.AlignLeft
        elide: Text.ElideRight
        wrapMode: label.wrapMode
        maximumLineCount: label.maximumLineCount
        lineHeight: label.lineHeight
    }

    // Long titles scroll back and forth. Pausing keeps the spot, so nothing jumps on resume.
    SequentialAnimation {
        id: scroll
        running: root.scrolling
        paused: running && !root.live
        loops: Animation.Infinite
        PauseAnimation { duration: 2200 }
        NumberAnimation {
            target: root; property: "offset"
            to: root.width - label.implicitWidth - 4
            duration: Math.max(800, (label.implicitWidth - root.width) * 32)
            easing.type: Easing.InOutSine
        }
        PauseAnimation { duration: 1600 }
        NumberAnimation { target: root; property: "offset"; to: 0; duration: 500; easing.type: Easing.InOutQuad }
    }
}
