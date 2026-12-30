import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "Paths.js" as Paths
import "SvgPath.js" as SvgPath

// Shape / frame: any outline (built-in, your own SVG path, or cut out by an image) with a solid,
// gradient (linear/radial/rotating conic), image or blurred-album-art fill, and a solid,
// gradient or spinning-neon border — dashed, dotted or "marching".
ElementBase {
    id: root
    readonly property string shape: v("shape")
    readonly property bool maskShape: shape === "mask"
    readonly property string fillType: shape === "brackets" ? "none" : v("fillType")
    readonly property string strokeType: maskShape ? "none" : v("strokeType")
    readonly property real sw: strokeType === "none" ? 0 : v("strokeWidth")
    readonly property bool liquid: shape === "blob" && v("liquid")
    readonly property bool morphing: shape === "morph"
    readonly property bool organic: morphing || liquid
    readonly property bool vectorFill: !maskShape && ["solid", "linear", "radial", "conic"].indexOf(fillType) >= 0
    readonly property bool layeredFill: maskShape || fillType === "image" || fillType === "cover"
    readonly property string dash: v("dash")
    readonly property bool wantsBlur: v("blurBehind")
    // Resized players: corners (and bumps) keep their size, or grow and shrink with the shape.
    readonly property real cornerK: v("radiusMode") === "scale" && el && el.w > 0 && el.h > 0
                                    ? Math.max(0.05, Math.min(width / el.w, height / el.h)) : 1
    readonly property var cornerList: {
        const c = raw("corners");
        return c && c.length === 4 ? c.map(r => r * cornerK) : c;
    }
    // Glass and depth over the whole shape (gloss, 3D edge, inner glow).
    readonly property bool hasMaterial: v("gloss") > 0 || v("bevel") > 0 || v("innerGlow") > 0
    layer.enabled: hasMaterial && canShade
    layer.smooth: true
    layer.textureSize: texSize
    layer.effect: MaterialFx {
        props: ({ gloss: root.v("gloss"), glossSize: root.v("glossSize"), bevel: root.v("bevel"), bevelSize: root.v("bevelSize"),
                  bevelStyle: root.v("bevelStyle"), innerGlow: root.v("innerGlow") })
        glowTint: root.v("innerGlowColor")
        texScale: root.texScale
    }
    readonly property size texSize: Qt.size(Math.max(1, Math.ceil(width * texScale)), Math.max(1, Math.ceil(height * texScale)))
    // Picture fills are decoded at 256, 512 or 1024 px: enough for the frame, stable while resizing.
    readonly property int decodeSize: {
        const need = Math.max(texSize.width, texSize.height);
        return need <= 256 ? 256 : need <= 512 ? 512 : 1024;
    }

    readonly property color c1: v("fill")
    readonly property color c2: v("fill2")
    readonly property bool has3: raw("fill3") !== ""
    readonly property color c3: has3 ? v("fill3") : c2
    readonly property color s1: v("stroke")
    readonly property color s2: v("stroke2")
    readonly property bool hasS3: raw("stroke3") !== ""
    readonly property color s3: hasS3 ? v("stroke3") : s2

    // Animations pause (keeping their pose) instead of stopping: nothing jumps when they resume.
    // The organic shapes mix waves at 0.7, 1.1, 1.3… times this clock: it runs ten turns before it
    // starts over, so every wave is back exactly where it began and the loop is seamless.
    property real phase: 0
    NumberAnimation on phase {
        running: root.organic
        paused: running && !root.moves
        from: 0; to: Math.PI * 20
        duration: 70000
        loops: Animation.Infinite
    }
    property real fillSpin: 0
    NumberAnimation on fillSpin {
        running: root.fillType === "conic" && root.v("spin") > 0
        paused: running && !root.moves
        from: 0; to: 360
        duration: Math.max(200, root.v("spin") * 1000)
        loops: Animation.Infinite
    }
    property real strokeSpin: 0
    NumberAnimation on strokeSpin {
        running: root.sw > 0 && root.strokeType === "conic"
        paused: running && !root.moves
        from: 0; to: 360
        duration: Math.max(200, root.v("strokeSpin") * 1000)
        loops: Animation.Infinite
    }
    property real dashOffset: 0
    NumberAnimation on dashOffset {
        running: root.sw > 0 && root.dash !== "none" && root.v("dashSpeed") > 0
        paused: running && !root.moves
        from: 0; to: root.dash === "dotted" ? -2 : -5.5
        duration: 1000 / Math.max(0.05, root.v("dashSpeed"))
        loops: Animation.Infinite
    }

    // ---- shapes that transform with the music ----
    // The sound only drives the outline while the player is live; when it pauses, the shape
    // relaxes smoothly instead of freezing mid-wobble (and costs nothing afterwards).
    property real soundGain: root.moves ? 1 : 0
    Behavior on soundGain { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
    readonly property var zeroEnergy: [0, 0, 0, 0, 0, 0, 0, 0]
    readonly property var energyNow: organic && soundGain > 0.001 ? Audio.energy : zeroEnergy
    readonly property var morphForms: Paths.morphSets[v("morphForms")] || Paths.morphSets.soft
    property real morphPos: 0
    readonly property var organicOpts: {
        if (!organic)
            return undefined;
        const n = morphForms.length, base = Math.floor(morphPos);
        return {
            from: morphing ? morphForms[((base % n) + n) % n] : "blob",
            to: morphing ? morphForms[(((base + 1) % n) + n) % n] : "blob",
            mix: morphing ? morphPos - base : 0,
            t: phase,
            energy: energyNow.map(e => e * soundGain),
            wobble: v("wobble"),
            punch: (soundGain > 0.001 ? Audio.bass : 0) * soundGain * v("wobble")
        };
    }
    NumberAnimation {
        id: morphStep
        target: root
        property: "morphPos"
        duration: 750
        easing.type: Easing.InOutCubic
        onFinished: if (root.morphPos >= root.morphForms.length) root.morphPos -= root.morphForms.length // same form: no jump
    }
    function nextForm() {
        if (morphStep.running)
            return;
        morphStep.to = Math.floor(morphPos) + 1;
        morphStep.start();
    }
    Connections { // morph on strong beats
        target: Audio
        enabled: root.morphing && root.moves && root.v("morphTrigger") === "beat"
        function onBeatDetected(strength) { if (strength > 0.35) root.nextForm(); }
    }
    Timer { // or every few seconds
        interval: Math.max(500, root.v("morphSeconds") * 1000)
        repeat: true
        running: root.morphing && root.moves && root.v("morphTrigger") === "time"
        onTriggered: root.nextForm()
    }
    Binding { // or follow the bass, between the first two forms
        target: root
        property: "morphPos"
        value: Math.min(0.999, (root.soundGain > 0.001 ? Audio.bass : 0) * root.soundGain * 1.3)
        when: root.morphing && root.moves && root.v("morphTrigger") === "bass"
    }

    readonly property string pathData: {
        if (shape === "custom")
            return SvgPath.fit(raw("path"), raw("viewBox"), width, height, v("keepAspect"), sw / 2, !!raw("legacyBounds"));
        if (maskShape)
            return Paths.rounded(0, 0, width, height, 0);
        return Paths.frame(shape, width, height, {
            radius: v("radius") * cornerK, corners: cornerList, bump: v("bump") * cornerK, sides: v("sides"), inner: v("inner"),
            exponent: v("exponent"), strokeWidth: sw, t: phase, energy: 0, organic: organicOpts
        });
    }
    // Your own SVG fills like SVG does (nonzero, or even-odd when asked); the built-in shapes cut
    // their holes with even-odd.
    readonly property int fillRule: shape === "custom" && v("fillRule") !== "evenodd" ? ShapePath.WindingFill : ShapePath.OddEvenFill
    readonly property var dashes: dash === "dotted" ? [0.01, Math.max(0.5, v("dashGap"))] : [Math.max(0.5, v("dashLength")), Math.max(0.5, v("dashGap"))]
    readonly property var lin: Paths.linearPoints(v("angle"), width, height)

    // ---------------- fill gradients ----------------
    LinearGradient {
        id: fillLinear
        x1: root.lin.x1; y1: root.lin.y1; x2: root.lin.x2; y2: root.lin.y2
        GradientStop { position: 0; color: root.c1 }
        GradientStop { position: root.has3 ? 0.5 : 1; color: root.c2 }
        GradientStop { position: 1; color: root.c3 }
    }
    RadialGradient {
        id: fillRadial
        centerX: root.width / 2; centerY: root.height / 2
        focalX: centerX; focalY: centerY
        centerRadius: Math.max(root.width, root.height) / 2
        GradientStop { position: 0; color: root.c1 }
        GradientStop { position: root.has3 ? 0.5 : 1; color: root.c2 }
        GradientStop { position: 1; color: root.c3 }
    }
    ConicalGradient {
        id: fillConic
        centerX: root.width / 2; centerY: root.height / 2
        angle: root.v("angle") + root.fillSpin
        GradientStop { position: 0; color: root.c1 }
        GradientStop { position: root.has3 ? 0.33 : 0.5; color: root.c2 }
        GradientStop { position: root.has3 ? 0.66 : 0.5; color: root.c3 }
        GradientStop { position: 1; color: root.c1 }
    }
    readonly property var activeFillGradient: fillType === "linear" ? fillLinear
        : fillType === "radial" ? fillRadial : fillType === "conic" ? fillConic : null

    // ---------------- vector fill ----------------
    Shape {
        anchors.fill: parent
        visible: root.vectorFill
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.fillType === "solid" ? root.c1 : "transparent"
            fillGradient: root.activeFillGradient
            fillRule: root.fillRule
            PathSvg { path: root.vectorFill ? root.pathData : "" }
        }
    }

    // ---------------- picture fill (image / album art), or a shape cut out by an image ----------------
    Loader {
        anchors.fill: parent
        active: root.canShade && root.layeredFill && root.fillType !== "none"
        sourceComponent: Item {
            Item {
                id: content
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: root.texSize

                Shape { // color/gradient (when the shape is cut out by an image)
                    anchors.fill: parent
                    visible: root.maskShape && root.fillType !== "image" && root.fillType !== "cover"
                    ShapePath {
                        strokeWidth: -1
                        strokeColor: "transparent"
                        fillColor: root.fillType === "solid" ? root.c1 : "transparent"
                        fillGradient: root.activeFillGradient
                        PathSvg { path: "M0 0 H" + root.width + " V" + root.height + " H0 Z" }
                    }
                }
                Item {
                    anchors.fill: parent
                    visible: root.fillType === "image" || root.fillType === "cover"
                    // No picture (yet): a gradient in the palette colors, underneath.
                    Rectangle {
                        anchors.fill: parent
                        visible: !fillImg.shown
                        gradient: Gradient {
                            GradientStop { position: 0; color: root.now ? root.now.color("auto:main") : "#ff8fc7" }
                            GradientStop { position: 1; color: root.now ? root.now.color("auto:dark") : "#1d1a2b" }
                        }
                    }
                    // The blur reads a layer the size of the frame, and it never switches off while
                    // a new picture loads (a new cover, or a decode size after a resize): the old one
                    // stays until the new one is ready, so the fill never blinks or goes missing.
                    Item {
                        id: picture
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true
                        layer.smooth: true
                        layer.textureSize: root.texSize
                        Image {
                            id: fillImg
                            // True once a picture is on screen; it stays true while the next one loads.
                            property bool shown: false
                            anchors.fill: parent
                            source: root.fillType === "cover" ? (root.now ? root.now.artUrl : "") : root.assetUrl(root.raw("fillImage"))
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            retainWhileLoading: true
                            // Decoded at a size that only changes in big steps (not on every pixel of a resize).
                            sourceSize: Qt.size(root.decodeSize, root.decodeSize)
                            onStatusChanged: {
                                if (status === Image.Ready)
                                    shown = true;
                                else if (status === Image.Error || status === Image.Null)
                                    shown = false;
                            }
                            onSourceChanged: if (String(source) === "") shown = false
                        }
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: picture
                        blurEnabled: root.v("fillBlur") > 0
                        blur: root.v("fillBlur")
                        blurMax: 64
                        autoPaddingEnabled: false
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "black"
                        opacity: root.v("fillDim")
                    }
                }
            }

            // The outline (or the cut-out image) is drawn once in white; a tiny shader keeps the
            // picture only where it is, with the outline's anti-aliased edges.
            Item {
                id: maskItem
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: root.texSize
                Shape {
                    anchors.fill: parent
                    visible: !root.maskShape
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        strokeColor: "transparent"
                        fillColor: "white"
                        fillRule: root.fillRule
                        PathSvg { path: root.maskShape ? "" : root.pathData }
                    }
                }
                Image {
                    anchors.fill: parent
                    visible: root.maskShape
                    source: root.maskShape ? root.assetUrl(root.raw("maskImage")) : ""
                    sourceSize: root.texSize
                    fillMode: Image.Stretch
                    smooth: true
                }
            }
            ShaderEffect {
                anchors.fill: parent
                readonly property var source: content
                readonly property var maskSource: maskItem
                fragmentShader: "qrc:/shaders/alphamask.frag.qsb"
            }
        }
    }

    // The software scene graph has no shader masks. Clip a still photo to the same
    // outline, or use the album palette for a backdrop that would normally be blurred.
    Loader {
        anchors.fill: parent
        active: !root.canShade && !root.maskShape && root.layeredFill
        sourceComponent: Canvas {
            readonly property url photo: root.fillType === "image" ? root.assetUrl(root.raw("fillImage")) : ""
            readonly property color topColor: root.now ? root.now.main : "#ff8fc7"
            readonly property color bottomColor: root.now ? root.now.dark : "#1d1a2b"
            readonly property real dim: root.v("fillDim")
            readonly property string outline: root.pathData
            onOutlineChanged: requestPaint()
            onTopColorChanged: if (!photo.toString()) requestPaint()
            onBottomColorChanged: if (!photo.toString()) requestPaint()
            onDimChanged: requestPaint()
            Image {
                id: still
                visible: false
                source: parent.photo
                fillMode: Image.PreserveAspectFit
                sourceSize: Qt.size(root.decodeSize, root.decodeSize)
                onStatusChanged: parent.requestPaint()
            }
            onImageLoaded: requestPaint()
            onPhotoChanged: {
                if (photo.toString()) loadImage(photo, Qt.size(root.decodeSize, root.decodeSize));
                requestPaint();
            }
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.path = outline;
                ctx.clip();
                if (still.status === Image.Ready && isImageLoaded(photo)) {
                    const k = Math.max(width / still.implicitWidth, height / still.implicitHeight);
                    const w = k * still.implicitWidth, h = k * still.implicitHeight;
                    ctx.drawImage(photo, (width - w) / 2, (height - h) / 2, w, h);
                } else {
                    const g = ctx.createLinearGradient(0, 0, 0, height);
                    g.addColorStop(0, topColor);
                    g.addColorStop(1, bottomColor);
                    ctx.fillStyle = g;
                    ctx.fillRect(0, 0, width, height);
                }
                ctx.fillStyle = Qt.rgba(0, 0, 0, dim);
                ctx.fillRect(0, 0, width, height);
            }
        }
    }

    // ---------------- solid border ----------------
    Shape {
        anchors.fill: parent
        visible: root.sw > 0 && root.strokeType === "solid"
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.s1
            strokeWidth: root.sw
            strokeStyle: root.dash === "none" ? ShapePath.SolidLine : ShapePath.DashLine
            dashPattern: root.dashes
            dashOffset: root.dashOffset
            capStyle: root.dash === "dotted" || root.shape === "brackets" ? ShapePath.RoundCap : ShapePath.FlatCap
            joinStyle: root.shape === "pixel" ? ShapePath.MiterJoin : ShapePath.RoundJoin
            PathSvg { path: root.sw > 0 && root.strokeType === "solid" ? root.pathData : "" }
        }
    }

    // ---------------- gradient / spinning neon border ----------------
    // The stroke is drawn once in white; a tiny shader paints the gradient through its alpha.
    Loader {
        anchors.fill: parent
        active: root.sw > 0 && (root.strokeType === "gradient" || root.strokeType === "conic")
        sourceComponent: Item {
            Shape {
                id: strokeShape
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: root.texSize
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "white"
                    strokeWidth: root.sw
                    strokeStyle: root.dash === "none" ? ShapePath.SolidLine : ShapePath.DashLine
                    dashPattern: root.dashes
                    dashOffset: root.dashOffset
                    capStyle: root.dash === "dotted" || root.shape === "brackets" ? ShapePath.RoundCap : ShapePath.FlatCap
                    joinStyle: root.shape === "pixel" ? ShapePath.MiterJoin : ShapePath.RoundJoin
                    PathSvg { path: root.pathData }
                }
            }
            ShaderEffect {
                anchors.fill: parent
                readonly property var source: strokeShape
                readonly property vector4d c1: Qt.vector4d(root.s1.r, root.s1.g, root.s1.b, root.s1.a)
                readonly property vector4d c2: Qt.vector4d(root.s2.r, root.s2.g, root.s2.b, root.s2.a)
                readonly property vector4d c3: Qt.vector4d(root.s3.r, root.s3.g, root.s3.b, root.s3.a)
                readonly property real conic: root.strokeType === "conic" ? 1 : 0
                readonly property real three: root.hasS3 ? 1 : 0
                readonly property real angle: root.strokeSpin * Math.PI / 180
                readonly property real aspect: root.width / Math.max(1, root.height)
                fragmentShader: "qrc:/shaders/gradient.frag.qsb"
            }
        }
    }
}
