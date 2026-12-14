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

    // Hearts, notes, stars, paws, sparkles, snow, bubbles or your own image. Paused (not
    // stopped) when the player rests, so particles freeze in place instead of vanishing.
    ParticleSystem {
        id: sys
        anchors.fill: parent
        paused: !root.live
    }

    Emitter {
        id: emitter
        system: sys
        // Where particles are born depends on the direction.
        x: root.dir === "out" ? root.width / 2 - 4 : root.dir === "left" ? root.width - 8 : 0
        y: root.dir === "up" ? root.height - 8 : root.dir === "out" ? root.height / 2 - 4 : 0
        width: root.dir === "out" || root.dir === "left" || root.dir === "right" ? 8 : root.width
        height: root.dir === "left" || root.dir === "right" ? root.height : 8
        emitRate: root.v("rate")
        lifeSpan: {
            const dist = root.dir === "out" ? Math.min(root.width, root.height) / 2
                : (root.dir === "left" || root.dir === "right") ? root.width : root.height;
            return Math.max(700, dist / Math.max(1, root.spd) * 1000);
        }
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
        enabled: root.live && root.visible && root.v("beatBurst")
        function onBeatDetected(strength) { emitter.burst(Math.max(1, Math.round(root.v("burstCount") * strength))); }
    }
}
