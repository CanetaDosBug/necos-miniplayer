import QtQuick

// Gloss, 3D edge and inner glow over a layered item (use it as `layer.effect`). The settings come
// from the element's props: gloss, glossSize, bevel, bevelSize, bevelStyle, innerGlow, innerGlowColor.
ShaderEffect {
    id: fx
    property var props: ({})
    property real texScale: 1
    function p(k, d) { return props && props[k] !== undefined && props[k] !== null ? props[k] : d; }
    readonly property string style: p("bevelStyle", "soft")

    readonly property point texel: Qt.point(1 / Math.max(1, width * texScale), 1 / Math.max(1, height * texScale))
    readonly property real pxScale: texScale
    readonly property real gloss: p("gloss", 0)
    readonly property real glossSize: p("glossSize", 0.48)
    readonly property real bevel: p("bevel", 0)
    readonly property real bevelSize: p("bevelSize", 6)
    readonly property real bevelHard: style === "hard" || style === "hardsunken" ? 1 : 0
    readonly property real bevelSunken: style === "sunken" || style === "hardsunken" ? 1 : 0
    readonly property real innerGlow: p("innerGlow", 0)
    property color glowTint: "#ccffffff"
    property color lightTint: bevelHard > 0.5 ? "#ffffffff" : "#e6ffffff"
    property color shadeTint: bevelHard > 0.5 ? "#ff404040" : "#99000000"
    readonly property vector4d glowColor: Qt.vector4d(glowTint.r, glowTint.g, glowTint.b, glowTint.a)
    readonly property vector4d lightColor: Qt.vector4d(lightTint.r, lightTint.g, lightTint.b, lightTint.a)
    readonly property vector4d shadeColor: Qt.vector4d(shadeTint.r, shadeTint.g, shadeTint.b, shadeTint.a)
    fragmentShader: "qrc:/shaders/material.frag.qsb"
}
