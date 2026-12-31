import QtQuick

// Soft glow or drop shadow *behind* an item: a blurred, tinted silhouette of `source`.
// The item itself keeps rendering normally on top, so text and edges stay sharp.
Item {
    id: fx
    property Item source
    property color color: "#aaff8fc7"
    property real radius: 16    // blur radius, logical pixels
    property real offsetX: 0
    property real offsetY: 0
    property real strength: 1
    property real outlineWidth: 0
    property real pixelScale: 1 // outside zoom, keeps the mip choice right

    // Blur radius actually used: a huge one would only make a huge, empty texture.
    readonly property real blurRadius: Math.max(0, Math.min(80, radius))
    readonly property real pad: Math.ceil(blurRadius + outlineWidth + 2)
    readonly property real res: outlineWidth > 0 ? Math.max(1, pixelScale * Screen.devicePixelRatio) : 0.5 // the glow is blurry anyway: half resolution is plenty
    x: -pad + offsetX
    y: -pad + offsetY
    width: (source ? source.width : 0) + pad * 2
    height: (source ? source.height : 0) + pad * 2

    ShaderEffectSource {
        id: silhouette
        visible: false
        sourceItem: fx.source
        sourceRect: Qt.rect(-fx.pad, -fx.pad, fx.width, fx.height)
        textureSize: Qt.size(Math.max(8, Math.ceil(fx.width * fx.res)), Math.max(8, Math.ceil(fx.height * fx.res)))
        mipmap: true
        smooth: true
        hideSource: false
    }

    ShaderEffect {
        anchors.fill: parent
        readonly property var source: silhouette
        readonly property vector4d tint: Qt.vector4d(fx.color.r, fx.color.g, fx.color.b, fx.color.a)
        readonly property point spread: Qt.point(fx.blurRadius / Math.max(1, fx.width), fx.blurRadius / Math.max(1, fx.height))
        // Mip level whose texels span about a third of the radius, minus the level the GPU
        // already picks for drawing this texture at its on-screen size.
        readonly property real lodBias: Math.max(0, Math.log2(Math.max(1, fx.blurRadius / 3 * fx.res)))
                                        - Math.log2(fx.res / Math.max(0.25, Screen.devicePixelRatio * fx.pixelScale))
        readonly property real strength: fx.strength
        // Outline stays on the letters even when the shadow is offset.
        readonly property vector4d outline: Qt.vector4d(fx.outlineWidth / fx.width, fx.outlineWidth / fx.height,
                                                        fx.offsetX / fx.width, fx.offsetY / fx.height)
        fragmentShader: "qrc:/shaders/glow.frag.qsb"
    }
}
