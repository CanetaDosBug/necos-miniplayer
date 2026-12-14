import QtQuick

// Used by `--render`: draws a player with sample data and saves it as PNG (thumbnails, tests, demos).
Window {
    id: host
    property string skinJson
    property real renderScale: 2
    property color background: "transparent"
    color: background
    width: Math.ceil(renderer.width * renderScale)
    height: Math.ceil(renderer.height * renderScale)
    // Hidden, grabWindow() renders offscreen on the GPU. Animated sequences and HTML (Chromium)
    // need a really exposed window, so in those cases C++ shows it behind everything for a moment.
    visible: false

    Item {
        scale: host.renderScale
        transformOrigin: Item.TopLeft
        SkinRenderer {
            id: renderer
            skin: host.skinJson ? JSON.parse(host.skinJson) : null
            demo: true
            forceDemo: true
            pixelScale: host.renderScale
        }
    }
}
