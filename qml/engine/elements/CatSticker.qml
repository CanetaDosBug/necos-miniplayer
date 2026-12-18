import QtQuick
import QtQuick.Shapes

// A vector kitty sitting, wagging its tail and blinking. Drawn on a 100×100 board.
Item {
    id: cat
    property color color: "#ffd6a5"
    property color accent: "#ff8fab"
    property color ink: "#3b2f3f"
    property real speed: 1
    property bool dance: true
    property bool live: true

    readonly property color light: Qt.lighter(color, 1.12)
    property real tail: 0
    property real blink: 1

    SequentialAnimation on tail {
        loops: Animation.Infinite
        running: cat.visible
        paused: running && !cat.live
        NumberAnimation { from: -16; to: 16; duration: 700 / cat.speed; easing.type: Easing.InOutSine }
        NumberAnimation { from: 16; to: -16; duration: 700 / cat.speed; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on blink {
        loops: Animation.Infinite
        running: cat.visible
        paused: running && !cat.live
        PauseAnimation { duration: 3200 }
        NumberAnimation { to: 0.1; duration: 70 }
        NumberAnimation { to: 1; duration: 90 }
        PauseAnimation { duration: 180 }
        NumberAnimation { to: 0.1; duration: 70 }
        NumberAnimation { to: 1; duration: 90 }
    }

    Item {
        width: 100; height: 100
        anchors.centerIn: parent
        scale: Math.min(cat.width, cat.height) / 100

        // Tail (behind the body), swinging around its base.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            transform: Rotation { origin.x: 64; origin.y: 90; angle: cat.tail }
            ShapePath {
                strokeColor: cat.color; strokeWidth: 7
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M62 90 C84 92 93 78 88 63 C86 56 89 51 94 52" }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { // body
                fillColor: cat.color; strokeWidth: -1; strokeColor: "transparent"
                PathSvg { path: "M30 97 C24 80 29 60 50 58 C71 60 76 80 70 97 Z" }
            }
            ShapePath { // tummy
                fillColor: cat.light; strokeWidth: -1; strokeColor: "transparent"
                PathSvg { path: "M41 96 C38 84 42 72 50 72 C58 72 62 84 59 96 Z" }
            }
            ShapePath { // paws
                fillColor: cat.light; strokeColor: Qt.darker(cat.color, 1.15); strokeWidth: 1
                PathSvg { path: "M35 97 a7 4.5 0 1 1 14 0 Z M51 97 a7 4.5 0 1 1 14 0 Z" }
            }
        }

        // Head: bobs a little on the beat.
        Item {
            anchors.fill: parent
            transform: Rotation { origin.x: 50; origin.y: 60; angle: cat.dance && cat.live ? Audio.beat * 7 - 2 : 0 }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { // ears
                    fillColor: cat.color; strokeWidth: -1; strokeColor: "transparent"
                    PathSvg { path: "M30 36 L29 13 L47 26 Z M70 36 L71 13 L53 26 Z" }
                }
                ShapePath {
                    fillColor: cat.accent; strokeWidth: -1; strokeColor: "transparent"
                    PathSvg { path: "M33.5 31 L33 19.5 L43 27 Z M66.5 31 L67 19.5 L57 27 Z" }
                }
                ShapePath { // head
                    fillColor: cat.color; strokeWidth: -1; strokeColor: "transparent"
                    PathSvg { path: "M28 42 A22 19 0 1 1 72 42 A22 19 0 1 1 28 42 Z" }
                }
                ShapePath { // cheeks
                    fillColor: Qt.rgba(cat.accent.r, cat.accent.g, cat.accent.b, 0.55); strokeWidth: -1; strokeColor: "transparent"
                    PathSvg { path: "M33 49 a4 2.4 0 1 0 8 0 a4 2.4 0 1 0 -8 0 Z M59 49 a4 2.4 0 1 0 8 0 a4 2.4 0 1 0 -8 0 Z" }
                }
                ShapePath { // nose
                    fillColor: cat.accent; strokeWidth: -1; strokeColor: "transparent"
                    PathSvg { path: "M47.6 46.5 L52.4 46.5 L50 49.3 Z" }
                }
                ShapePath { // mouth + whiskers
                    fillColor: "transparent"; strokeColor: cat.ink; strokeWidth: 1.1
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: "M50 49.3 Q48 52.5 45.6 51 M50 49.3 Q52 52.5 54.4 51 M29 45 L39 46.5 M29.5 50 L39 49 M71 45 L61 46.5 M70.5 50 L61 49" }
                }
            }

            Repeater {
                model: [40.5, 59.5]
                Rectangle {
                    required property real modelData
                    x: modelData - 3; y: 37.5
                    width: 6; height: 7.5; radius: 3
                    color: cat.ink
                    transform: Scale { origin.y: 3.75; yScale: cat.blink }
                    Rectangle { x: 3.4; y: 1.4; width: 1.8; height: 1.8; radius: 0.9; color: "white" }
                }
            }
        }
    }
}
