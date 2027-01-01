import QtQuick

// Used by `--render`: draws a player with sample data and saves it as PNG (thumbnails, tests, demos).
Window {
    id: host
    property string skinJson
    property real renderScale: 2
    // Never more than 8192 pixels on a side, however big the player and the scale.
    readonly property int maxSide: Math.floor(8192 / Screen.devicePixelRatio)
    readonly property real usedScale: Math.min(renderScale, maxSide / Math.max(1, renderer.width, renderer.height))
    property color background: "transparent"
    // `--size WxH`: shows the player resized to that size (0 = its designed size)
    property real viewWidth: 0
    property real viewHeight: 0
    // The moment to photograph: what the sample song says instead (title, artist, album, art),
    // how far along it is (0..1), the volume (-1 = as it is), paused, the mouse over the player.
    property var song: ({})
    property real at: -1
    property real volume: -1
    property bool paused: false
    property bool hover: false
    property alias player: renderer
    onSceneGraphError: (error, message) => Floating.graphicsFailed(message)
    Component.onCompleted: {
        const now = renderer.now;
        now.demoSays = song;
        now.demoVolume = volume;
        now.demoPlaying = !paused;
        // The player comes after its song: one that starts with another would be caught changing it.
        renderer.skin = JSON.parse(skinJson);
        if (at >= 0) {
            now.demoHeld = true;
            now.demoPos = at * now.length;
        }
    }
    color: background
    width: Math.min(maxSide, Math.ceil(renderer.width * usedScale))
    height: Math.min(maxSide, Math.ceil(renderer.height * usedScale))
    // Hidden, grabWindow() renders offscreen on the GPU. Animated sequences and HTML (Chromium)
    // need a really exposed window, so in those cases C++ shows it behind everything for a moment.
    visible: false

    Item {
        scale: host.usedScale
        transformOrigin: Item.TopLeft
        SkinRenderer {
            id: renderer
            demo: true
            forceDemo: true
            running: !host.paused
            hovered: host.hover
            pixelScale: host.usedScale
            viewWidth: host.viewWidth > 0 ? Math.min(4000, host.viewWidth) : designWidth
            viewHeight: host.viewHeight > 0 ? Math.min(4000, host.viewHeight) : designHeight
        }
    }
}
