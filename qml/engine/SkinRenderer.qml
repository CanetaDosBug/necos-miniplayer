import QtQuick

// Draws a whole player from its JSON. The same component runs the floating player, the editor and the gallery.
Item {
    id: renderer
    property var skin: null
    property int rev: 0          // o editor incrementa quando muda algo dentro de `skin`
    property bool demo: false
    property bool forceDemo: false
    property bool editMode: false
    property bool running: true  // false = animations paused (gallery card at rest, music paused…)
    property bool active: true   // false = window hidden: not even the clock needs to tick
    property real pixelScale: 1  // outside zoom (editor/player scale/gallery), keeps textures sharp
    property bool hovered: false
    property bool preview: false // gallery thumbnail

    readonly property alias now: nowPlaying
    signal galleryRequested()
    signal hideRequested()
    signal collapseRequested()

    width: skin && skin.canvas ? skin.canvas.width : 360
    height: skin && skin.canvas ? skin.canvas.height : 140

    NowPlaying {
        id: nowPlaying
        demo: renderer.demo
        forceDemo: renderer.forceDemo
        running: renderer.active
        onGalleryRequested: renderer.galleryRequested()
        onHideRequested: renderer.hideRequested()
        onCollapseRequested: renderer.collapseRequested()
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
        }
    }
}
