import QtQuick
import "Schema.js" as Schema

// A picture as it would be printed or shown somewhere else: newspaper dots, an engraving, two
// inks, big pixels, teletext (see print.frag). It works on a layer (or any texture) with mipmaps.
ShaderEffect {
    property var source
    property string look
    property color ink
    property color paper
    property real cell: 4
    property real degrees: 45
    property real contrast: 1
    property real levels: 6
    property real texels: 1 // texture pixels in one of the element's
    property point tones: Qt.point(0, 1) // how light is black, how light is white
    readonly property size size: Qt.size(width, height)
    readonly property real mode: Schema.looks.indexOf(look) + 1
    readonly property real angle: degrees * Math.PI / 180
    fragmentShader: "qrc:/shaders/print.frag.qsb"
}
