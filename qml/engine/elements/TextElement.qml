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
    }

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
    }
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
