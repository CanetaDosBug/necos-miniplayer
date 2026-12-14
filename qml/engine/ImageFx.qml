import QtQuick

// GPU image effect: removes a background color (chroma key), shifts hue, saturation and brightness.
ShaderEffect {
    property var source
    property color keyColor: "#00ff00"
    property real tolerance: 0.3
    property real softness: 0.08
    property real chroma: 0
    property real hue: 0
    property real saturation: 1
    property real brightness: 0
    fragmentShader: "qrc:/shaders/imagefx.frag.qsb"
}
