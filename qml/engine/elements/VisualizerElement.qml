import QtQuick
import Necos

// Sound spectrum, painted straight from C++ (bars, mirror, wave, radial, circle, dots, scope).
ElementBase {
    id: root
    readonly property real k: Math.max(1, root.pixelScale) * Screen.devicePixelRatio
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
        bands: root.v("bands")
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
