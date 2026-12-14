import QtQuick

// A burst of little icons (sparkles, hearts, stars, notes) flying out of a point and fading.
// Created on demand and destroyed when it is done.
Item {
    id: burst
    property string icon: "sparkle"
    property color color: "white"
    property int count: 9
    property real reach: 46      // how far they fly, logical pixels
    property real size: 12
    property int duration: 700
    property real t: 0
    width: 0
    height: 0

    function rnd(i, k) { return (Math.sin(i * 12.9898 + k * 78.233 + seed) * 43758.5453) % 1; }
    readonly property real seed: Math.random() * 100

    Repeater {
        model: burst.count
        Icon {
            required property int index
            readonly property real angle: index / burst.count * Math.PI * 2 + Math.abs(burst.rnd(index, 1)) * 0.6
            readonly property real dist: burst.reach * (0.6 + Math.abs(burst.rnd(index, 2)) * 0.6)
            readonly property real e: 1 - Math.pow(1 - burst.t, 3)
            width: burst.size * (0.7 + Math.abs(burst.rnd(index, 3)) * 0.6)
            height: width
            x: Math.cos(angle) * dist * e - width / 2
            y: Math.sin(angle) * dist * e - height / 2 - (burst.icon === "heart" || burst.icon === "note" ? 10 * e : 0)
            rotation: burst.rnd(index, 4) * 60 * e
            scale: 0.4 + 0.8 * Math.sin(Math.PI * Math.min(1, burst.t * 1.6))
            opacity: 1 - Math.pow(burst.t, 2)
            name: burst.icon
            color: burst.color
        }
    }
    NumberAnimation on t {
        from: 0
        to: 1
        duration: burst.duration
        running: true
        onFinished: burst.destroy()
    }
}
