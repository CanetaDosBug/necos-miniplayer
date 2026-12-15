pragma Singleton
import QtQuick

QtObject {
    readonly property color bg: "#131119"
    readonly property color panel: "#1a1722"
    readonly property color panel2: "#221e2c"
    readonly property color panel3: "#2b2638"
    readonly property color hover: "#2f2940"
    readonly property color border: "#2e2939"
    readonly property color borderStrong: "#433a57"
    readonly property color text: "#f3eff9"
    readonly property color dim: "#a59eb8"
    readonly property color faint: "#8e87a4" // ≥ 4.5:1 on bg, panel and panel2 (WCAG AA)
    readonly property color accent: "#ff8fc7"
    readonly property color accent2: "#b07cff"
    readonly property color accentInk: "#2a0f1f"
    readonly property color danger: "#ff6b86"
    readonly property color ok: "#7ee0a8"
    readonly property color selection: "#c49bff"
    readonly property int radius: 14
    readonly property int radiusSmall: 9
    readonly property string font: "Adwaita Sans"   // bundled with the app
    readonly property string mono: "Adwaita Mono"   // bundled with the app
}
