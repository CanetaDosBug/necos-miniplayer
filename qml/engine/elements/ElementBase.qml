import QtQuick
import "Schema.js" as Schema
import "Layout.js" as Sizing

Item {
    id: base
    property var el
    property var now
    property var assets
    property bool editMode
    property bool live: true
    property real pixelScale: 1
    // Not moved/rotated/scaled by anything: text may use hinted, pixel-exact glyphs.
    property bool steady: true
    // Gallery thumbnail: visualizers show a sample spectrum when there is no sound.
    property bool preview: false
    // Decorations may move (spin, sway, drift, wave): live, on show, and "Reduce motion" is off. What
    // shows the music itself (visualizers, the orb, lyrics, progress) is not a decoration.
    readonly property bool moves: live && visible && !(now && now.reduceMotion)
    // Shader effects run (not with the software renderer, where an item with one would vanish:
    // there it shows without its gloss, bevel or color effects).
    readonly property bool canShade: base.GraphicsInfo.api !== GraphicsInfo.Software

    readonly property var p: el && el.props ? el.props : ({})
    // Pixels per logical pixel for offscreen textures: exactly what ends up on screen (zoom ×
    // screen scale). Bigger would alias when shrunk (gallery cards), smaller would blur.
    readonly property real texScale: Sizing.textureScale(Math.max(0.25, pixelScale) * Screen.devicePixelRatio, width, height)

    // Raw property value, or the catalog default.
    function raw(key) {
        const x = p[key];
        return x === undefined || x === null ? Schema.def(el ? el.type : "", key) : x;
    }

    // Like raw(), but resolves automatic colors ("auto:main" = album-art color) and, when the
    // player is tinted with the album colors, turns its colors toward the album's.
    function v(key) {
        const x = raw(key);
        if (typeof x === "string" && now) {
            if (x.startsWith("auto:"))
                return now.color(x);
            if (now.tint && x.charAt(0) === "#" && Schema.isColorKey(el ? el.type : "", key))
                return now.tinted(x);
        }
        return x;
    }

    // A font without italics of its own is slanted. Windows slants its thinnest weight then, unless
    // the weight is asked for by this name too.
    function axes(weight, italic) {
        return italic && Qt.platform.os === "windows" ? { "wght": Number(weight) } : ({});
    }

    function assetUrl(ref) {
        if (!ref || !String(ref).startsWith("asset:") || !assets)
            return "";
        const data = assets[String(ref).slice(6)];
        return data ? Skins.assetUrl(data) : "";
    }

    function act(action) {
        if (now && !editMode)
            now.act(action);
    }
}
