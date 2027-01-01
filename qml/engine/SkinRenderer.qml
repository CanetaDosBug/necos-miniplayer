import QtQuick
import QtQuick.Shapes
import "Layout.js" as Sizing
import "Schema.js" as Schema

// Draws a whole player from its JSON. The same component runs the floating player, the editor and the gallery.
Item {
    id: renderer
    property var skin: null
    property int rev: 0          // the editor bumps it when something inside `skin` changes
    property bool demo: false
    property bool forceDemo: false
    property bool editMode: false
    property int picked: -1 // in the editor: the layer being edited
    property bool running: true  // false = animations paused (gallery card at rest, music paused…)
    property bool active: true   // false = window hidden: not even the clock needs to tick
    property bool frozen: !active // the song stands still on it: what follows it would go on for nobody
    property real pixelScale: 1  // outside zoom (editor/player scale/gallery), keeps textures sharp
    property bool hovered: false
    property bool preview: false // gallery thumbnail
    property bool reduceMotion: false // no song-change or click effects, no text transitions, still decorations
    // Resizable players: the size it is shown at (defaults to the designed size).
    property real viewWidth: designWidth
    property real viewHeight: designHeight

    readonly property alias now: nowPlaying
    // The editor changes `skin` in place and bumps `rev`: whatever is read from it follows rev.
    readonly property real designWidth: { rev; return skin && skin.canvas ? skin.canvas.width : 360; }
    readonly property real designHeight: { rev; return skin && skin.canvas ? skin.canvas.height : 140; }
    readonly property var windowSettings: { rev; return skin && skin.window ? skin.window : ({}); }
    signal galleryRequested()
    signal hideRequested()
    signal collapseRequested()
    signal menuRequested(point scenePos)
    signal hintRequested(string text)

    width: viewWidth
    height: viewHeight

    // ---- effect settings (skin.window) ----
    function setting(k, d) { const w = windowSettings; return w[k] !== undefined && w[k] !== null && w[k] !== "" ? w[k] : d; }
    readonly property string songEffect: setting("songChange", "ripple")
    readonly property real songStrength: setting("songChangeStrength", 1)
    readonly property int songTime: setting("songChangeTime", 0) // 0 = the effect's own length
    readonly property string clickEffect: setting("clickEffect", windowSettings.clickRipple === false ? "none" : "ripple")
    readonly property real clickSize: setting("clickSize", 1)
    function tintOf(key, fallback) {
        const c = setting(key, "");
        return c ? nowPlaying.color(c) : fallback;
    }

    // "Tint with album colors": the player's main hue, so the whole palette turns together.
    readonly property real keyHue: {
        rev;
        if (!skin || !skin.elements || !setting("albumTint", false))
            return -1;
        let x = 0, y = 0;
        for (const e of skin.elements) {
            const p = e.props || {};
            for (const k in p) {
                if (typeof p[k] !== "string" || p[k].charAt(0) !== "#" || !Schema.isColorKey(e.type, k))
                    continue;
                const c = Qt.color(p[k]);
                if (c.hslHue < 0 || c.hslSaturation < 0.25 || c.a < 0.25)
                    continue;
                // The more colorful and the bigger, the more it counts.
                const weight = c.hslSaturation * c.a * Math.sqrt(Math.max(1, (e.w || 1) * (e.h || 1)));
                x += Math.cos(c.hslHue * 2 * Math.PI) * weight;
                y += Math.sin(c.hslHue * 2 * Math.PI) * weight;
            }
        }
        if (Math.abs(x) + Math.abs(y) < 1e-6)
            return -1;
        const h = Math.atan2(y, x) / (2 * Math.PI);
        return h - Math.floor(h);
    }

    NowPlaying {
        id: nowPlaying
        tint: !!renderer.setting("albumTint", false)
        tintAmount: renderer.setting("albumTintAmount", 1)
        tintKeyHue: renderer.keyHue
        demo: renderer.demo
        forceDemo: renderer.forceDemo
        sample: { renderer.rev; return renderer.skin && renderer.skin.meta && renderer.skin.meta.sample || 0; }
        running: renderer.active
        frozen: renderer.frozen
        showsClock: { renderer.rev; return Schema.usesClock(renderer.skin); }
        reduceMotion: renderer.reduceMotion
        onGalleryRequested: renderer.galleryRequested()
        onHideRequested: renderer.hideRequested()
        onCollapseRequested: renderer.collapseRequested()
        onMenuRequested: (p) => renderer.menuRequested(p)
        onHintRequested: (text) => renderer.hintRequested(text)
        onRippleRequested: (p, tint) => renderer.clickFx(p, tint)
        // A new song: the player greets it with the effect the player chose.
        onTrackSerialChanged: {
            if (renderer.editMode || !renderer.active || renderer.preview)
                return;
            renderer.songFx(renderer.songEffect);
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
    readonly property int hostCount: hosts.count

    // ---- song change ----
    // An unsupported shader would hide the player for the whole effect.
    readonly property bool canShade: renderer.GraphicsInfo.api !== GraphicsInfo.Software
    readonly property var shaderModes: ({ glitch: 1, pixelate: 2, zoomblur: 3, flash: 4, colorwave: 5, shine: 6, wave: 7, split: 8, flicker: 9 })
    readonly property var burstIcons: ({ sparkles: "sparkle", hearts: "heart", stars: "star", notes: "note" })
    function songFx(effect) {
        if (editMode || preview || !visible || effect === "none" || reduceMotion)
            return;
        const tint = tintOf("songChangeColor", nowPlaying.main);
        const k = songStrength;
        const ms = (d) => songTime > 0 ? songTime : d;
        if (effect === "ripple") {
            ripple(renderer.mapToItem(null, width / 2, height / 2), tint, 0.75 * k, ms(750));
        } else if (shaderModes[effect] !== undefined) {
            if (!canShade)
                return;
            playerFx.mode = shaderModes[effect];
            playerFx.strength = k;
            playerFx.tint = Qt.vector4d(tint.r, tint.g, tint.b, 1);
            playerFx.seed = Math.random() * 10;
            fxAnim.duration = ms(effect === "shine" ? 1100 : effect === "colorwave" ? 1200 : effect === "flicker" ? 900 : 650);
            fxAnim.restart();
        } else if (burstIcons[effect] !== undefined) {
            burst(width / 2, height / 2, burstIcons[effect], tint, Math.round(14 * Math.max(0.5, k)),
                  Math.min(width, height) * 0.55 * Math.max(0.5, k), 14, ms(1100));
        } else {
            moveAnim.kind = effect;
            moveAnim.amount = k;
            moveAnim.duration = ms(effect === "spin" ? 700 : 520);
            moveT.restart();
        }
    }

    // ---- click (buttons) ----
    function clickFx(scenePos, tint) {
        if (editMode || preview || !visible || clickEffect === "none" || reduceMotion)
            return;
        const p = renderer.mapFromItem(null, scenePos.x, scenePos.y);
        const c = tintOf("clickColor", tint);
        const k = clickSize;
        if (clickEffect === "ripple")
            ripple(scenePos, c, k, 750);
        else if (clickEffect === "ring")
            ringComp.createObject(fxLayer, { x: p.x, y: p.y, color: c, reach: 34 * k });
        else if (clickEffect === "glow")
            glowComp.createObject(fxLayer, { x: p.x, y: p.y, color: c, reach: 30 * k });
        else if (clickEffect === "shine" && canShade) {
            playerFx.mode = shaderModes.shine;
            playerFx.strength = 0.8 * k;
            fxAnim.duration = 700;
            fxAnim.restart();
        } else if (burstIcons[clickEffect] !== undefined)
            burst(p.x, p.y, burstIcons[clickEffect], c, 8, 34 * k, 10 * Math.max(0.7, k), 650);
    }

    function burst(x, y, icon, color, count, reach, size, duration) {
        burstComp.createObject(fxLayer, { x: x, y: y, icon: icon, color: color, count: count, reach: reach, size: size, duration: duration });
    }

    // ---- ripple across the whole player (refraction ring) ----
    function ripple(scenePos, tint, strength, duration) {
        if (editMode || preview || !visible || !canShade)
            return;
        const p = renderer.mapFromItem(null, scenePos.x, scenePos.y);
        rippleFx.center = Qt.point(p.x / Math.max(1, width), p.y / Math.max(1, height));
        rippleFx.tint = Qt.vector4d(tint.r, tint.g, tint.b, 1);
        rippleFx.strength = strength;
        // The ring travels until it has crossed the farthest corner.
        const fx = Math.max(p.x, width - p.x), fy = Math.max(p.y, height - p.y);
        rippleFx.reach = Math.sqrt(fx * fx + fy * fy) / Math.max(1, height) + 0.1;
        rippleAnim.duration = duration || 750;
        rippleAnim.restart();
    }

    Item {
        id: content
        width: renderer.width
        height: renderer.height
        transformOrigin: Item.Center
        transform: Scale {
            id: squash
            origin.x: content.width / 2
            origin.y: moveAnim.kind === "bounce" ? content.height : content.height / 2
        }
        Repeater {
            id: hosts
            model: {
                renderer.rev;
                return renderer.skin && renderer.skin.elements ? renderer.skin.elements.length : 0;
            }
            delegate: ElementHost {
                required property int index
                // Layer order = list order (layers with effects never jump the queue); an open
                // pop-up (the volume slider) goes over everything while it is open.
                z: index + (content && content.popupOpen === true ? 10000 : 0)
                el: {
                    renderer.rev;
                    return renderer.skin.elements[index];
                }
                now: nowPlaying
                assets: renderer.skin ? renderer.skin.assets : ({})
                editMode: renderer.editMode
                picked: index === renderer.picked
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
    }

    // Moves of the whole player: pulse, pop, shake, bounce, jelly, spin. One clock drives them.
    QtObject {
        id: moveAnim
        property string kind: "pulse"
        property real amount: 1
        property int duration: 520
    }
    property real moveProgress: 1
    NumberAnimation on moveProgress {
        id: moveT
        running: false
        from: 0
        to: 1
        duration: moveAnim.duration
    }
    Binding {
        target: content
        property: "scale"
        value: {
            const t = renderer.moveProgress, k = moveAnim.amount;
            if (t >= 1) return 1;
            if (moveAnim.kind === "pulse") return 1 + 0.03 * k * Math.sin(Math.PI * t) * (1 - t * 0.3);
            if (moveAnim.kind === "pop") return 1 + 0.07 * k * Math.sin(Math.PI * Math.min(1, t * 1.4)) * (1 - t);
            return 1;
        }
    }
    Binding {
        target: content
        property: "x"
        value: {
            const t = renderer.moveProgress;
            return moveAnim.kind === "shake" && t < 1 ? Math.sin(t * Math.PI * 10) * 5 * moveAnim.amount * (1 - t) : 0;
        }
    }
    Binding {
        target: content
        property: "rotation"
        value: {
            const t = renderer.moveProgress;
            return moveAnim.kind === "spin" && t < 1 ? Math.sin(t * Math.PI * 4) * 4 * moveAnim.amount * (1 - t) : 0;
        }
    }
    Binding {
        target: squash
        property: "yScale"
        value: {
            const t = renderer.moveProgress, k = moveAnim.amount;
            if (t >= 1) return 1;
            if (moveAnim.kind === "bounce") return 1 - 0.08 * k * Math.sin(Math.PI * Math.min(1, t * 2)) * (t < 0.5 ? 1 : -0.5);
            if (moveAnim.kind === "jelly") return 1 + 0.06 * k * Math.sin(t * Math.PI * 5) * (1 - t);
            return 1;
        }
    }
    Binding {
        target: squash
        property: "xScale"
        value: {
            const t = renderer.moveProgress, k = moveAnim.amount;
            if (t >= 1) return 1;
            if (moveAnim.kind === "bounce") return 1 + 0.05 * k * Math.sin(Math.PI * Math.min(1, t * 2)) * (t < 0.5 ? 1 : -0.5);
            if (moveAnim.kind === "jelly") return 1 - 0.06 * k * Math.sin(t * Math.PI * 5) * (1 - t);
            return 1;
        }
    }

    // While an effect plays, the player is drawn through it from a texture, then goes back to
    // being drawn directly (sharp, and free).
    readonly property bool texturing: rippleAnim.running || fxAnim.running
    ShaderEffectSource {
        id: snapshot
        visible: false
        sourceItem: renderer.texturing ? content : null
        hideSource: renderer.texturing
        live: true
        smooth: true
        readonly property real k: Sizing.textureScale(Math.max(0.25, renderer.pixelScale) * Screen.devicePixelRatio, renderer.width, renderer.height)
        textureSize: Qt.size(Math.ceil(renderer.width * k), Math.ceil(renderer.height * k))
    }
    ShaderEffect {
        id: rippleFx
        anchors.fill: parent
        visible: rippleAnim.running && !fxAnim.running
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
    ShaderEffect {
        id: playerFx
        anchors.fill: parent
        visible: fxAnim.running
        readonly property var source: snapshot
        property real mode: 0
        property real progress: 0
        property real strength: 1
        property vector4d tint: Qt.vector4d(1, 1, 1, 1)
        readonly property point texel: Qt.point(1 / Math.max(1, width), 1 / Math.max(1, height))
        readonly property real aspect: width / Math.max(1, height)
        property real seed: 0
        fragmentShader: "qrc:/shaders/playerfx.frag.qsb"
    }
    NumberAnimation {
        id: fxAnim
        target: playerFx
        property: "progress"
        from: 0
        to: 1
        duration: 650
        easing.type: Easing.Linear
    }

    // Bursts, rings and glows sit on top of everything.
    Item {
        id: fxLayer
        anchors.fill: parent
        z: 10
    }
    Component { id: burstComp; BurstFx {} }
    Component {
        id: ringComp
        Item { // a ring that spreads out from the click and fades
            id: ring
            property real reach: 34
            property color color: "white"
            property real t: 0
            Rectangle {
                width: ring.reach * 2 * ring.t
                height: width
                radius: width / 2
                x: -width / 2
                y: -height / 2
                color: "transparent"
                border.color: ring.color
                border.width: 2.5 * (1 - ring.t) + 0.5
                opacity: 1 - ring.t
            }
            NumberAnimation on t { from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic; onFinished: ring.destroy() }
        }
    }
    Component {
        id: glowComp
        Item { // a soft glow that blooms where you clicked
            id: glow
            property real reach: 30
            property color color: "white"
            property real t: 0
            Shape {
                x: -glow.reach
                y: -glow.reach
                width: glow.reach * 2
                height: glow.reach * 2
                scale: 0.4 + 0.8 * glow.t
                opacity: Math.sin(Math.PI * glow.t) * 0.9
                ShapePath {
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: glow.reach; centerY: glow.reach; focalX: centerX; focalY: centerY
                        centerRadius: glow.reach
                        GradientStop { position: 0; color: glow.color }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    PathAngleArc { centerX: glow.reach; centerY: glow.reach; radiusX: glow.reach; radiusY: glow.reach; startAngle: 0; sweepAngle: 360 }
                }
            }
            NumberAnimation on t { from: 0; to: 1; duration: 550; onFinished: glow.destroy() }
        }
    }
}
