import QtQuick
import QtQuick.Shapes

// The "ball that throws waves on the bass": pulses with the bass and fires a ring on every beat.
ElementBase {
    id: root
    readonly property real reach: v("rippleSize")
    readonly property real d: Math.min(width, height) / reach
    property int nextRing: 0

    Repeater {
        id: rings
        model: 6
        Rectangle {
            id: ring
            required property int index
            anchors.centerIn: parent
            width: root.d; height: root.d
            radius: width / 2
            color: "transparent"
            border.color: root.v("rippleColor")
            border.width: root.v("rippleWidth")
            opacity: 0
            antialiasing: true

            property real maxOpacity: 1
            function fire(strength) {
                anim.stop();
                maxOpacity = 0.35 + 0.65 * strength;
                anim.start();
            }
            ParallelAnimation {
                id: anim
                NumberAnimation { target: ring; property: "scale"; from: 1; to: root.reach; duration: 1100; easing.type: Easing.OutCubic }
                NumberAnimation { target: ring; property: "opacity"; from: ring.maxOpacity; to: 0; duration: 1100; easing.type: Easing.InQuad }
            }
        }
    }

    Connections {
        target: Audio
        enabled: root.live && root.visible && root.v("ripples")
        function onBeatDetected(strength) {
            const ring = rings.itemAt(root.nextRing);
            if (ring) ring.fire(strength);
            root.nextRing = (root.nextRing + 1) % rings.count;
        }
    }

    Item {
        anchors.centerIn: parent
        width: root.d; height: root.d
        scale: root.live ? 1 + root.v("pulse") * Audio.bass : 1

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: root.d / 2; centerY: root.d / 2
                    focalX: root.d * 0.4; focalY: root.d * 0.35
                    centerRadius: root.d / 2
                    GradientStop { position: 0; color: root.v("color") }
                    GradientStop { position: 1; color: root.v("color2") }
                }
                PathAngleArc {
                    centerX: root.d / 2; centerY: root.d / 2
                    radiusX: root.d / 2; radiusY: root.d / 2
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        CoverElement {
            visible: root.v("showCover")
            anchors.fill: parent
            anchors.margins: root.d * (1 - root.v("coverSize")) / 2
            el: ({ type: "cover", props: { shape: "circle", spin: root.v("spinCover"), spinSeconds: 10, placeholder: "#00000000",
                                           placeholderImage: root.raw("placeholderImage") } })
            now: root.now
            assets: root.assets
            live: root.live
            pixelScale: root.pixelScale
        }
    }
}
