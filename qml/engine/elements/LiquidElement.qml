import QtQuick

// Liquid / lava lamp: soft blobs drift, swell with the music and melt into each other when they
// meet. Drawn by a small shader; the motion pauses with the player (no jump on resume).
ElementBase {
    id: root
    // One long loop (0..1); the shader moves every blob a whole number of turns per loop, so it
    // starts over without a jump.
    property real time: 0
    NumberAnimation on time {
        running: true
        paused: !root.moves
        from: 0
        to: 1
        duration: 600 * 1000 / Math.max(0.05, root.v("speed"))
        loops: Animation.Infinite
    }
    // The sound only pushes the blobs while the player is live, and lets go smoothly.
    property real soundGain: root.moves ? 1 : 0
    Behavior on soundGain { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

    ShaderEffect {
        anchors.fill: parent
        readonly property color topColor: root.v("color")
        readonly property color bottomColor: root.v("color2")
        readonly property color ringColor: root.v("outlineColor")
        readonly property vector4d c1: Qt.vector4d(topColor.r, topColor.g, topColor.b, topColor.a)
        readonly property vector4d c2: Qt.vector4d(bottomColor.r, bottomColor.g, bottomColor.b, bottomColor.a)
        readonly property vector4d edge: root.v("outline") ? Qt.vector4d(ringColor.r, ringColor.g, ringColor.b, ringColor.a) : Qt.vector4d(0, 0, 0, 0)
        readonly property real time: root.time
        readonly property real count: Math.max(2, Math.min(8, root.v("blobs")))
        readonly property real blobSize: root.v("size")
        readonly property real bass: root.soundGain > 0.001 ? Audio.bass * root.soundGain : 0
        readonly property real mid: root.soundGain > 0.001 ? Audio.mid * root.soundGain : 0
        readonly property real treble: root.soundGain > 0.001 ? Audio.treble * root.soundGain : 0
        readonly property real react: root.v("react")
        readonly property real aspect: width / Math.max(1, height)
        readonly property real aa: Math.max(0.02, 2.2 / Math.max(1, height * Screen.devicePixelRatio * Math.max(0.25, root.pixelScale)) * 8)
        readonly property real edgeWidth: root.v("outlineWidth")
        fragmentShader: "qrc:/shaders/liquid.frag.qsb"
    }
}
