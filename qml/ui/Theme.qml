pragma Singleton
import QtQuick

// One warm surface for the collection. Lines divide sections, mark inputs and outline focus.
QtObject {
    readonly property color bg: "#1c1b1a"
    readonly property color panel: "#252422"
    readonly property color field: "#201f1e"
    readonly property color hover: "#0fffffff"
    readonly property color press: "#19ffffff"
    readonly property color ring: "#20ffffff"
    readonly property color ringStrong: "#38ffffff"
    readonly property color fieldLine: "#57ffffff" // under fields, slider tracks, switches that are off (3:1)

    readonly property color mat: "#161514"
    readonly property color matLine: "#302f2d"
    readonly property color matInk: "#cecac3"
    readonly property color matTick: "#716f6a"
    readonly property color ruler: bg
    readonly property color rulerSpan: panel

    readonly property color text: "#f5f1e9"
    readonly property color dim: "#beb9af"
    readonly property color disabled: "#aaa59c"
    readonly property color accent: "#ffb887"
    readonly property color accentHover: "#ffcca6"
    readonly property color accentInk: "#301b0f"
    readonly property color accentSoft: "#20ffb887"
    readonly property color danger: "#ff9a90"
    readonly property color dangerSoft: "#19ff7463"
    readonly property color ok: "#9ad6ad"
    readonly property color wait: accent

    // The light surface a player can be looked at on (the gallery's shelf, the editor's desk), and
    // the inks that read on it.
    readonly property color desk: "#ecebe6"
    readonly property color deskText: "#201f1e"
    readonly property color deskDim: "#5d5e59"
    readonly property color deskAccent: "#8f4714"
    readonly property color deskHover: "#12000000"
    readonly property color deskPress: "#20000000"

    readonly property int unit: 4
    readonly property int gap: 8
    readonly property int inset: 16
    readonly property int margin: 24
    readonly property int radius: 4
    readonly property int radiusDialog: 8
    readonly property int hit: 40

    readonly property string font: "Adwaita Sans"
    readonly property string mono: "Adwaita Mono"
    readonly property int small: 12
    readonly property int body: 13
    readonly property int title: 15
    readonly property int heading: 20

    readonly property bool reduceMotion: AppInfo.reduceMotion
    readonly property var curve: [0.23, 1, 0.32, 1, 1, 1]
    readonly property int enter: reduceMotion ? 0 : 140
    readonly property int exit: reduceMotion ? 0 : 100
    readonly property int pressTime: reduceMotion ? 0 : 100
    readonly property int hoverTime: reduceMotion ? 0 : 90
    readonly property real pressScale: reduceMotion ? 1 : 0.98
    readonly property real enterScale: reduceMotion ? 1 : 0.99
}
