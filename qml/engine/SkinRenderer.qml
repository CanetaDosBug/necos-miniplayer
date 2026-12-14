import QtQuick
import "Layout.js" as Layout

// Draws a whole player from its JSON. The same component runs the floating player, the editor and the gallery.
Item {
    id: renderer
    property var skin: null
    property int rev: 0          // the editor bumps it when something inside `skin` changes
    property bool demo: false
    property bool forceDemo: false
    property bool editMode: false
    property bool running: true  // false = animations paused (gallery card at rest, music paused…)
    property bool active: true   // false = window hidden: not even the clock needs to tick
    property real pixelScale: 1  // outside zoom (editor/player scale/gallery), keeps textures sharp
    property bool hovered: false
    property bool preview: false // gallery thumbnail
    // Resizable players: the size it is shown at (defaults to the designed size).
    property real viewWidth: designWidth
    property real viewHeight: designHeight

    readonly property alias now: nowPlaying
    readonly property real designWidth: skin && skin.canvas ? skin.canvas.width : 360
    readonly property real designHeight: skin && skin.canvas ? skin.canvas.height : 140
    readonly property var windowSettings: skin && skin.window ? skin.window : ({})
    signal galleryRequested()
    signal hideRequested()
    signal collapseRequested()
    signal menuRequested(point scenePos)

    width: viewWidth
    height: viewHeight

    NowPlaying {
        id: nowPlaying
        demo: renderer.demo
        forceDemo: renderer.forceDemo
        running: renderer.active
        onGalleryRequested: renderer.galleryRequested()
        onHideRequested: renderer.hideRequested()
        onCollapseRequested: renderer.collapseRequested()
        onMenuRequested: (p) => renderer.menuRequested(p)
        onRippleRequested: (p, tint) => {
            if (renderer.windowSettings.clickRipple !== false)
                renderer.ripple(p, tint, 1);
        }
        // A new song: the player can greet it with a ripple from the middle or a soft pulse.
        onTrackSerialChanged: {
            if (renderer.editMode || !renderer.active || renderer.preview)
                return;
            const fx = renderer.windowSettings.songChange || "ripple";
            if (fx === "ripple")
                renderer.ripple(renderer.mapToItem(null, renderer.width / 2, renderer.height / 2), nowPlaying.main, 0.75);
            else if (fx === "pulse")
                pulse.restart();
        }
    }

    // Frame elements that asked for "glass" (blur what is behind).
    function blurHosts() {
        const out = [];
        for (let i = 0; i < hosts.count; ++i) {
            const h = hosts.itemAt(i);
            if (h && h.el && h.el.type === "frame" && h.el.props && h.el.props.blurBehind && h.el.visible !== false && h.shownNow)
                out.push(h);
        }
        return out;
    }

    function hostAt(i) { return hosts.itemAt(i); }

    // ---- ripple across the whole player ----
    function ripple(scenePos, tint, strength) {
        if (editMode || preview || !visible)
            return;
        const p = renderer.mapFromItem(null, scenePos.x, scenePos.y);
        rippleFx.center = Qt.point(p.x / Math.max(1, width), p.y / Math.max(1, height));
        rippleFx.tint = Qt.vector4d(tint.r, tint.g, tint.b, 1);
        rippleFx.strength = strength;
        // The ring travels until it has crossed the farthest corner.
        const fx = Math.max(p.x, width - p.x), fy = Math.max(p.y, height - p.y);
        rippleFx.reach = Math.sqrt(fx * fx + fy * fy) / Math.max(1, height) + 0.1;
        rippleAnim.restart();
    }

    Item {
        id: content
        width: renderer.width
        height: renderer.height
        transformOrigin: Item.Center
        Repeater {
            id: hosts
            model: {
                renderer.rev;
                return renderer.skin && renderer.skin.elements ? renderer.skin.elements.length : 0;
            }
            delegate: ElementHost {
                required property int index
                z: index // layer order = list order (layers with effects never jump the queue)
                el: {
                    renderer.rev;
                    return renderer.skin.elements[index];
                }
                now: nowPlaying
                assets: renderer.skin ? renderer.skin.assets : ({})
                editMode: renderer.editMode
                live: renderer.running
                pixelScale: renderer.pixelScale
                hovered: renderer.hovered
                preview: renderer.preview
                designWidth: renderer.designWidth
                designHeight: renderer.designHeight
                viewWidth: renderer.viewWidth
                viewHeight: renderer.viewHeight
            }
        }
        // Song changed: a soft "boop".
        SequentialAnimation {
            id: pulse
            NumberAnimation { target: content; property: "scale"; to: 1.025; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: content; property: "scale"; to: 1; duration: 360; easing.type: Easing.OutBack }
        }
    }

    // While a ripple travels, the player is drawn through a refraction shader, then goes back to
    // being drawn directly (sharp, and free).
    ShaderEffectSource {
        id: snapshot
        visible: false
        sourceItem: rippleAnim.running ? content : null
        hideSource: rippleAnim.running
        live: true
        smooth: true
        textureSize: Qt.size(Math.ceil(renderer.width * Math.max(0.25, renderer.pixelScale) * Screen.devicePixelRatio),
                             Math.ceil(renderer.height * Math.max(0.25, renderer.pixelScale) * Screen.devicePixelRatio))
    }
    ShaderEffect {
        id: rippleFx
        anchors.fill: parent
        visible: rippleAnim.running
        readonly property var source: snapshot
        property vector4d tint: Qt.vector4d(1, 1, 1, 1)
        property point center: Qt.point(0.5, 0.5)
        property real progress: 0
        readonly property real aspect: width / Math.max(1, height)
        property real reach: 1.5
        property real strength: 1
        fragmentShader: "qrc:/shaders/ripple.frag.qsb"
    }
    NumberAnimation {
        id: rippleAnim
        target: rippleFx
        property: "progress"
        from: 0
        to: 1
        duration: 750
        easing.type: Easing.OutCubic
    }
}
