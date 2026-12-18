import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "Paths.js" as Paths

// Album art: a rectangle (one radius, or one per corner) or a circle, spinning like a record if
// you want. A tiny shader draws the art, so it always fits the element exactly, at any size,
// zoom or screen scale, with smooth edges.
ElementBase {
    id: root
    readonly property bool circle: v("shape") === "circle"
    readonly property real cornerK: v("radiusMode") === "scale" && el && el.w > 0 && el.h > 0
                                    ? Math.max(0.05, Math.min(width / el.w, height / el.h)) : 1
    readonly property var radii: {
        if (circle)
            return [0, 0, 0, 0];
        const c = raw("corners");
        return Paths.corners(v("radius") * cornerK, c && c.length === 4 ? c.map(r => r * cornerK) : c, width, height);
    }
    // Glass over the art (an Aero-style sheen), drawn on top of everything, spinning or not.
    layer.enabled: v("gloss") > 0
    layer.smooth: true
    layer.textureSize: texSize
    layer.effect: MaterialFx { props: ({ gloss: root.v("gloss"), glossSize: 0.5 }); texScale: root.texScale }
    readonly property bool spin: v("spin")
    readonly property real holeSize: v("hole") ? v("holeSize") : 0
    readonly property size texSize: Qt.size(Math.max(1, Math.ceil(width * texScale)), Math.max(1, Math.ceil(height * texScale)))
    readonly property real borderW: v("borderWidth")

    Item {
        id: art
        width: root.width
        height: root.height
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: root.texSize

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(root.v("placeholder"), 1.35) }
                GradientStop { position: 1; color: root.v("placeholder") }
            }
            Image {
                id: placeholderImg
                anchors.fill: parent
                source: root.assetUrl(root.raw("placeholderImage"))
                sourceSize: root.texSize
                fillMode: Image.PreserveAspectCrop
            }
        }
        // A new cover comes in with the chosen transition; the previous one stays underneath (or
        // leaves) until it is done.
        Image {
            id: previous
            width: parent.width
            height: parent.height
            fillMode: Image.PreserveAspectCrop
            sourceSize: img.sourceSize
            visible: status === Image.Ready && root.swapping
            opacity: root.kind === "fade" || root.kind === "zoom" || root.kind === "spin" || root.kind === "blur" ? 1 : root.kind === "flip" ? (root.swapT < 0.5 ? 1 : 0) : 1
            x: root.kind === "push" ? -root.e * width : 0
            y: root.kind === "slideup" ? 0 : 0
            transform: Rotation { origin.x: previous.width / 2; origin.y: previous.height / 2; axis { x: 0; y: 1; z: 0 }
                                  angle: root.kind === "flip" ? Math.min(90, root.swapT * 2 * 90) : 0 }
        }
        Image {
            id: img
            width: parent.width
            height: parent.height
            source: root.now ? root.now.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(Math.min(720, root.texSize.width), Math.min(720, root.texSize.height))
            property bool ready: false
            property url shown: ""
            opacity: !ready ? 0 : root.kind === "fade" || root.kind === "zoom" || root.kind === "spin" || root.kind === "blur" ? root.e
                   : root.kind === "flip" ? (root.swapT < 0.5 ? 0 : 1) : 1
            x: root.kind === "slideleft" || root.kind === "push" ? (1 - root.e) * width : 0
            y: root.kind === "slideup" ? (1 - root.e) * height : 0
            scale: root.kind === "zoom" ? 1.3 - 0.3 * root.e : root.kind === "spin" ? 0.5 + 0.5 * root.e : 1
            rotation: root.kind === "spin" ? -120 * (1 - root.e) : 0
            transform: Rotation { origin.x: img.width / 2; origin.y: img.height / 2; axis { x: 0; y: 1; z: 0 }
                                  angle: root.kind === "flip" ? (root.swapT < 0.5 ? -90 : -90 + (root.swapT - 0.5) * 2 * 90) : 0 }
            layer.enabled: root.kind === "blur" && root.swapping
            layer.effect: MultiEffect { blurEnabled: true; blur: 1 - root.e; blurMax: 32 }
            onSourceChanged: {
                if (shown.toString() !== "" && shown !== source)
                    previous.source = shown;
                ready = false;
            }
            onStatusChanged: {
                if (status === Image.Ready) {
                    shown = source;
                    ready = true;
                    root.swapT = 0;
                    swap.restart();
                } else if (status === Image.Null || status === Image.Error) {
                    previous.source = "";
                    shown = "";
                    ready = false;
                }
            }
        }
    }

    // ---- cover transition ----
    readonly property string kind: v("transition") === "none" ? "none" : v("transition")
    property real swapT: 1
    readonly property bool swapping: swap.running
    readonly property real e: kind === "none" ? 1 : 1 - Math.pow(1 - swapT, 3)
    NumberAnimation {
        id: swap
        target: root
        property: "swapT"
        from: 0
        to: 1
        duration: root.kind === "none" ? 1 : Math.max(80, root.v("transitionTime"))
        onFinished: previous.source = ""
    }

    Item {
        id: spinner
        anchors.fill: parent

        ShaderEffect {
            anchors.fill: parent
            readonly property var source: art
            readonly property vector4d radii: Qt.vector4d(root.radii[0], root.radii[1], root.radii[2], root.radii[3])
            readonly property size size: Qt.size(width, height)
            readonly property real aa: 1 / Math.max(0.25, Screen.devicePixelRatio * Math.max(0.25, root.pixelScale))
            readonly property real ellipse: root.circle ? 1 : 0
            fragmentShader: "qrc:/shaders/roundmask.frag.qsb"
        }
        Rectangle { // record hole
            visible: root.holeSize > 0
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * root.holeSize
            height: width
            radius: width / 2
            color: root.v("holeColor")
            border.color: "#55ffffff"
            border.width: Math.min(1, width / 12)
            antialiasing: true
        }

        // Spins only while the music plays; pausing keeps the angle (no jump back to 0°).
        RotationAnimation on rotation {
            running: root.spin
            paused: running && !(root.moves && root.now && root.now.playing)
            from: 0
            to: 360
            duration: Math.max(200, root.v("spinSeconds") * 1000)
            loops: Animation.Infinite
        }
    }

    // No album art yet: a music note that stays upright even while the disc spins.
    Icon {
        anchors.centerIn: parent
        width: Math.min(root.width, root.height) * 0.42
        height: width
        name: "note"
        color: "#ccffffff"
        visible: img.status !== Image.Ready && placeholderImg.status !== Image.Ready && root.holeSize === 0
    }

    Shape {
        anchors.fill: parent
        visible: root.borderW > 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.v("borderColor")
            strokeWidth: root.borderW
            PathRectangle {
                x: root.borderW / 2
                y: root.borderW / 2
                width: root.width - root.borderW
                height: root.height - root.borderW
                topLeftRadius: root.circle ? width / 2 : Math.max(0, root.radii[0] - root.borderW / 2)
                topRightRadius: root.circle ? width / 2 : Math.max(0, root.radii[1] - root.borderW / 2)
                bottomRightRadius: root.circle ? width / 2 : Math.max(0, root.radii[2] - root.borderW / 2)
                bottomLeftRadius: root.circle ? width / 2 : Math.max(0, root.radii[3] - root.borderW / 2)
            }
        }
    }
}
