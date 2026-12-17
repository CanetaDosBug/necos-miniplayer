pragma Singleton
import QtQuick

// The app's design tokens ("Neco's cutting mat"): a quiet graphite workbench, one accent, and a
// green self-healing mat wherever a player sits. Skins bring the colour; the app frame stays out
// of the way.
QtObject {
    // ---- surfaces ----
    readonly property color bg: "#1e1f21"       // graphite: the app background
    readonly property color panel: "#2a2b2e"    // side panels, header, dialogs, menus
    readonly property color field: "#252629"    // inputs, on graphite or on a panel
    readonly property color hover: "#0fffffff"  // white 6 %: over anything
    readonly property color press: "#1affffff"  // white 10 %: pressed, selected
    readonly property color ring: "#14ffffff"   // white 8 %: elevation 1, structural dividers
    readonly property color ringStrong: "#24ffffff"

    // ---- the mat (only where a player sits) ----
    readonly property color mat: "#24463d"
    readonly property color matLine: "#3a6356"
    readonly property color matInk: "#cfe0d6"   // numbers and tags on the mat (7:1)

    // ---- ink ----
    readonly property color text: "#edebe4"     // chalk
    readonly property color dim: "#a3a49e"      // pencil: ≥ 4.5:1 on bg, panel and field
    readonly property color disabled: "#6b6c68"
    readonly property color accent: "#ff8fab"   // paw pink: the one accent, always solid
    readonly property color accentHover: "#ffa6bc"
    readonly property color accentInk: "#3a0d1a"
    readonly property color accentSoft: "#2eff8fab"
    readonly property color danger: "#ff5a4e"   // blade red
    readonly property color dangerSoft: "#26ff5a4e"
    readonly property color ok: "#8fd9a8"
    readonly property color wait: "#f2c66d"

    // ---- shape ----
    readonly property int radiusTag: 4
    readonly property int radius: 8             // buttons, fields, rows, menu items
    readonly property int radiusTile: 12        // gallery tiles (6 padding → 6 inside)
    readonly property int radiusDialog: 16      // dialogs, popups, menus (8 padding → 8 inside)
    readonly property int hit: 40               // smallest click target (desktop)

    // ---- type: 11 / 13 / 15 / 20 / 28, weights 400 and 600 ----
    readonly property string font: "Adwaita Sans" // bundled with the app
    readonly property string voice: "Fredoka"     // Neco's voice: welcome, empty states, toasts
    readonly property string mono: "Adwaita Mono" // code only (HTML/CSS, SVG paths, licenses)
    readonly property int small: 11
    readonly property int body: 13
    readonly property int title: 15
    readonly property int heading: 20
    readonly property int display: 28

    // ---- motion: one curve, short, and nothing at all when asked to keep still ----
    readonly property bool reduceMotion: AppInfo.reduceMotion
    readonly property var curve: [0.23, 1, 0.32, 1, 1, 1]
    readonly property int enter: 180
    readonly property int exit: 120
    readonly property int pressTime: 120
    readonly property int hoverTime: 100
    readonly property real pressScale: reduceMotion ? 1 : 0.96
    // Movement (scale, slide) only when motion is welcome; fades and colour stay.
    readonly property real enterScale: reduceMotion ? 1 : 0.97
}
