import QtQuick
import QtQuick.Shapes

// Album art: square, rounded, circle or spinning record. The outline clips the picture with
// smooth vector edges (no mask texture).
ElementBase {
    id: root
    readonly property string shape: v("shape")
    readonly property real rad: shape === "circle" ? Math.min(width, height) / 2
        : shape === "square" ? 0 : Math.min(v("radius"), Math.min(width, height) / 2)
    readonly property bool spin: v("spin")
    readonly property size texSize: Qt.size(Math.max(1, Math.ceil(width * texScale)), Math.max(1, Math.ceil(height * texScale)))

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
                fillMode: Image.PreserveAspectCrop
            }
        }
        Image {
            id: img
            anchors.fill: parent
            source: root.now ? root.now.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(Math.min(640, root.texSize.width), Math.min(640, root.texSize.height))
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
        }
    }

    Item {
        id: spinner
        anchors.fill: parent

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillItem: art
                PathRectangle {
                    x: 0; y: 0
                    width: root.width; height: root.height
                    radius: root.rad
                }
            }
        }
        Rectangle { // record hole
            visible: root.v("hole")
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.16
            height: width
            radius: width / 2
            color: "#1a1a1a"
            border.color: "#55ffffff"
            border.width: 1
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
        visible: img.status !== Image.Ready && placeholderImg.status !== Image.Ready && !root.v("hole")
    }

    Rectangle {
        anchors.fill: parent
        visible: root.v("borderWidth") > 0
        color: "transparent"
        radius: root.rad
        border.color: root.v("borderColor")
        border.width: root.v("borderWidth")
        antialiasing: true
    }
}
