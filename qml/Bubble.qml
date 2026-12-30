import QtQuick
import QtQuick.Shapes

// The collapsed player: the album art in a circle with a thin progress ring.
// Click to expand, drag to move, middle click to play/pause, right click for the menu.
Item {
    id: bubble
    property var now

    readonly property real frac: now && now.length > 0 ? Math.max(0, Math.min(1, now.position / now.length)) : 0
    readonly property color accent: now ? now.main : Theme.accent
    readonly property real ring: Math.max(2, width * 0.045)
    readonly property bool playing: !!now && now.playing

    HoverHandler { id: hh }

    Rectangle { // base disc
        anchors.fill: parent
        radius: width / 2
        color: Theme.mat
        border.color: Theme.ringStrong
        border.width: 1
    }

    CoverElement {
        id: art
        anchors.fill: parent
        anchors.margins: bubble.ring * 2.2
        el: ({ type: "cover", props: { shape: "circle", placeholder: Theme.panel.toString() } })
        now: bubble.now
        pixelScale: Floating.scale
        live: false
    }

    // Paused: a calm veil with a play sign. Hovered: an "expand" sign.
    Rectangle {
        anchors.fill: art
        radius: width / 2
        color: "#99000000"
        opacity: hh.hovered || !bubble.playing ? 1 : 0
        Behavior on opacity { Ease { duration: Theme.hoverTime } }
        Icon {
            anchors.centerIn: parent
            width: parent.width * 0.46
            height: width
            name: hh.hovered ? "expand" : "play"
            color: Theme.text
        }
    }

    Shape {
        id: ringShape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real r: (bubble.width - bubble.ring) / 2 - 1.5
        ShapePath { // track
            fillColor: "transparent"
            strokeColor: Theme.ringStrong
            strokeWidth: bubble.ring
            PathAngleArc {
                centerX: bubble.width / 2; centerY: bubble.height / 2
                radiusX: ringShape.r; radiusY: ringShape.r
                startAngle: -90; sweepAngle: 360
            }
        }
        ShapePath { // progress
            fillColor: "transparent"
            strokeColor: Qt.lighter(bubble.accent, 1.15)
            strokeWidth: bubble.ring
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: bubble.width / 2; centerY: bubble.height / 2
                radiusX: ringShape.r; radiusY: ringShape.r
                startAngle: -90; sweepAngle: Math.max(0.5, bubble.frac * 360)
            }
        }
    }
}
