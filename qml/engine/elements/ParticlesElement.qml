import QtQuick
import QtQuick.Particles

ElementBase {
    id: root
    readonly property string kind: v("kind")
    readonly property string dir: v("direction")
    readonly property bool iconKind: ["hearts", "notes", "stars", "paws"].indexOf(kind) >= 0
    readonly property real sz: v("size")
    readonly property real spd: v("speed")
    readonly property string iconName: kind === "hearts" ? "heart" : kind === "notes" ? "note" : kind === "stars" ? "star" : "paw"

    // Limits that hold whatever the skin says: every live particle (an Icon item, for hearts and
    // notes) costs memory, so there are never more than maxAlive at once, none lives longer than
    // maxLife, and the ones that leave the element for good are let go.
    readonly property int maxAlive: 400
    readonly property int maxLife: 45000
    // Long enough to cross the element at its speed (the slow midnight stars take 33 s).
    readonly property real life: {
        const dist = dir === "out" ? Math.min(width, height) / 2
            : (dir === "left" || dir === "right") ? width : height;
        return Math.min(maxLife, Math.max(700, dist / Math.max(1, spd) * 1000));
    }
    // Fewer per second when they live long, so the steady stream stays under maxAlive.
    readonly property real rate: Math.min(Math.max(0, v("rate")), 120, maxAlive / (life / 1000))
    // How far outside the element a particle may drift before it is removed.
    readonly property real escapeMargin: Math.max(48, sz * 3)

    // Hearts, notes, stars, paws, sparkles, snow, bubbles or your own image. Paused (not
    // stopped) when the player rests, so particles freeze in place instead of vanishing.
    ParticleSystem {
        id: sys
        anchors.fill: parent
        paused: !root.moves
    }
    // A ListView that lets a gallery card go invalidates its QML context before the items die;
    // a system still ticking then makes ItemParticle create delegates in a dead context (a
    // flood of "Cannot create a component in an invalid context"). Stop it first.
    Component.onDestruction: sys.stop()

    Emitter {
        id: emitter
        system: sys
        // Where particles are born depends on the direction.
        x: root.dir === "out" ? root.width / 2 - 4 : root.dir === "left" ? root.width - 8 : 0
        y: root.dir === "up" ? root.height - 8 : root.dir === "out" ? root.height / 2 - 4 : 0
        width: root.dir === "out" || root.dir === "left" || root.dir === "right" ? 8 : root.width
        height: root.dir === "left" || root.dir === "right" ? root.height : 8
        emitRate: root.rate
        maximumEmitted: root.maxAlive
        lifeSpan: root.life
        lifeSpanVariation: lifeSpan * 0.3
        size: root.sz
        sizeVariation: root.sz * 0.4
        endSize: root.kind === "sparkle" ? root.sz * 0.2 : root.sz
        velocity: AngleDirection {
            angle: root.dir === "up" ? 270 : root.dir === "down" ? 90 : root.dir === "left" ? 180 : 0
            angleVariation: root.dir === "out" ? 180 : 18
            magnitude: root.spd
            magnitudeVariation: root.spd * 0.4
        }
    }

    // Four bands around the element, `escapeMargin` away from it: a particle that gets there is gone.
    Repeater {
        model: 4
        Age {
            required property int index
            readonly property real band: 1000
            system: sys
            lifeLeft: 0
            once: true
            x: index === 0 ? -root.escapeMargin - band : index === 1 ? root.width + root.escapeMargin : -root.escapeMargin - band
            y: index === 2 ? -root.escapeMargin - band : index === 3 ? root.height + root.escapeMargin : -root.escapeMargin - band
            width: index < 2 ? band : root.width + (root.escapeMargin + band) * 2
            height: index < 2 ? root.height + (root.escapeMargin + band) * 2 : band
        }
    }

    Loader {
        anchors.fill: parent
        active: !root.iconKind
        sourceComponent: ImageParticle {
            system: sys
            source: root.kind === "image" ? root.assetUrl(root.raw("image"))
                  : root.kind === "sparkle" ? "qrc:///particleresources/star.png"
                  : root.kind === "snow" ? "qrc:///particleresources/fuzzydot.png"
                  : "qrc:///particleresources/glowdot.png"
            color: root.kind === "image" ? "white" : root.v("color")
            colorVariation: root.kind === "image" ? 0 : 0.15
            alpha: 0.9
            rotationVariation: root.kind === "sparkle" || root.kind === "image" ? 180 : 0
            rotationVelocityVariation: root.kind === "sparkle" ? 90 : root.kind === "image" ? 40 : 0
            entryEffect: ImageParticle.Fade
        }
    }

    Loader {
        anchors.fill: parent
        active: root.iconKind
        sourceComponent: ItemParticle {
            system: sys
            fade: true
            delegate: Icon {
                width: root.sz; height: root.sz
                name: root.iconName
                color: root.v("color")
            }
        }
    }

    Connections {
        target: Audio
        enabled: root.moves && root.visible && root.v("beatBurst")
        function onBeatDetected(strength) {
            emitter.burst(Math.max(1, Math.min(60, Math.round(root.v("burstCount") * Math.min(1, strength)))));
        }
    }
}
