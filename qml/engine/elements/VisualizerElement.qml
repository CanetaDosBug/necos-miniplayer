import QtQuick
import Necos
import "Layout.js" as Sizing

// Sound spectrum, painted straight from C++ (bars, mirror, wave, radial, circle, dots, scope).
ElementBase {
    id: root
    readonly property real k: Sizing.textureScale(Math.max(1, root.pixelScale) * Screen.devicePixelRatio, width, height)
    VisualizerItem {
        // Painted k× bigger and scaled back down: sharp at any zoom and screen scale.
        width: root.width * root.k
        height: root.height * root.k
        scale: 1 / root.k
        transformOrigin: Item.TopLeft
        renderScale: root.k
        live: root.live
        preview: root.preview
        style: root.v("style")
        // Resized players: bars keep their width and more of them fit (instead of fat, round ones).
        bands: {
            const n = root.v("bands"), style = root.v("style");
            if (!root.v("addBars") || !root.el || !(root.el.w > 0) || ["bars", "mirror", "dots", "radial"].indexOf(style) < 0)
                return n;
            const k = style === "radial" ? Math.min(root.width / root.el.w, root.height / root.el.h) : root.width / root.el.w;
            return Math.max(4, Math.min(96, Math.round(n * k)));
        }
        color: root.v("color")
        color2: root.v("color2")
        gap: root.v("gap")
        roundness: root.v("roundness")
        lineWidth: root.v("lineWidth")
        innerRadius: root.v("innerRadius")
        gain: root.v("gain")
        peaks: root.v("peaks")
        fill: root.v("fill")
        symmetric: root.v("symmetric")
        rainbow: root.v("rainbow")
    }
}
