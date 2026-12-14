import QtQuick
import QtQuick.Shapes
import "Paths.js" as Paths

// Album art: a rectangle (one radius, or one per corner) or a circle, spinning like a record if
// you want. A tiny shader draws the art, so it always fits the element exactly, at any size,
// zoom or screen scale, with smooth edges.
ElementBase {
    id: root
    readonly property bool circle: v("shape") === "circle"
    readonly property var radii: circle ? [0, 0, 0, 0] : Paths.corners(v("radius"), raw("corners"), width, height)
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
        // The previous art stays underneath while the next one fades in (smooth song changes).
        Image {
            id: previous
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: img.sourceSize
            visible: status === Image.Ready && img.opacity < 1
        }
        Image {
            id: img
            anchors.fill: parent
            source: root.now ? root.now.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(Math.min(720, root.texSize.width), Math.min(720, root.texSize.height))
            opacity: 0
            property url shown: ""
            onSourceChanged: {
                if (shown.toString() !== "" && shown !== source)
                    previous.source = shown;
                opacity = 0;
            }
            onStatusChanged: {
                if (status === Image.Ready) {
                    shown = source;
                    fadeIn.restart();
                } else if (status === Image.Null || status === Image.Error) {
                    previous.source = "";
                    shown = "";
                }
            }
            NumberAnimation on opacity {
                id: fadeIn
                running: false
                to: 1
                duration: 420
                easing.type: Easing.InOutQuad
                onFinished: previous.source = ""
            }
        }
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
            paused: running && !(root.live && root.now && root.now.playing)
            from: 0
            to: 360
            duration: root.v("spinSeconds") * 1000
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
