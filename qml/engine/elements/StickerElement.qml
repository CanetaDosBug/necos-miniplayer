import QtQuick

// Image / GIF / sticker: your files (PNG, animated GIF, WebP, SVG) or built-in stickers.
// Remove a background color, shift hues on the beat, keep pixel art sharp, use it as a
// 9-slice frame, tile it, and make the GIF animate only while the music plays.
ElementBase {
    id: root
    readonly property string src: String(raw("src"))
    readonly property bool builtin: src.startsWith("builtin:")
    readonly property string kind: builtin ? src.slice(8) : ""
    readonly property url url: builtin ? "" : assetUrl(src)
    readonly property bool isSvg: String(url).endsWith(".svg")
    readonly property string fit: v("fit")
    readonly property bool pixelated: !builtin && v("pixelated")
    readonly property string playback: v("playback")
    readonly property bool animating: moves && (playback === "always" || (playback === "music" && !!now && now.playing))

    property real hueKick: 0
    Behavior on hueKick { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Connections {
        target: Audio
        enabled: root.live && root.v("hueBeat")
        function onBeatDetected(strength) { root.hueKick += 40 * strength; }
    }
    readonly property bool fxOn: v("chroma") || v("hue") !== 0 || v("hueBeat") || v("saturation") !== 1 || v("brightness") !== 0

    Item {
        id: box
        anchors.fill: parent
        transform: Scale {
            origin.x: box.width / 2; origin.y: box.height / 2
            xScale: root.v("flip") ? -1 : 1
            yScale: root.v("flipV") ? -1 : 1
        }
        layer.enabled: root.fxOn && root.canShade
        layer.smooth: !root.pixelated
        layer.mipmap: !root.pixelated && root.pixelScale < 1
        layer.textureSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
        layer.effect: ImageFx {
            keyColor: root.v("chromaColor")
            tolerance: root.v("chromaTolerance")
            chroma: root.v("chroma") ? 1 : 0
            hue: (root.v("hue") + root.hueKick) * Math.PI / 180
            saturation: root.v("saturation")
            brightness: root.v("brightness")
        }

        Loader {
            anchors.fill: parent
            active: root.kind === "cat"
            sourceComponent: CatSticker {
                color: root.v("color")
                accent: root.v("color2")
                speed: root.v("speed")
                dance: root.v("beatSync")
                live: root.moves
            }
        }
        Icon {
            anchors.fill: parent
            visible: root.builtin && root.kind !== "cat"
            name: root.kind
            color: root.v("color")
        }
        AnimatedImage {
            id: anim
            anchors.fill: parent
            visible: !root.builtin && !root.isSvg && root.fit !== "nineslice"
            source: visible ? root.url : ""
            fillMode: root.fit === "cover" ? Image.PreserveAspectCrop : root.fit === "stretch" ? Image.Stretch
                    : root.fit === "tile" ? Image.Tile : Image.PreserveAspectFit
            playing: root.animating && frameCount > 1
            speed: root.v("gifSpeed") * (root.v("gifBeat") ? 0.45 + Audio.level * 1.8 : 1)
            smooth: !root.pixelated
            mipmap: !root.pixelated && root.fit !== "tile"
            cache: true
        }
        Image {
            anchors.fill: parent
            visible: !root.builtin && root.isSvg && root.fit !== "nineslice"
            source: visible ? root.url : ""
            fillMode: anim.fillMode
            sourceSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
            smooth: true
        }
        BorderImage {
            anchors.fill: parent
            visible: !root.builtin && root.fit === "nineslice"
            source: visible ? root.url : ""
            border { left: root.v("slice"); right: root.v("slice"); top: root.v("slice"); bottom: root.v("slice") }
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: !root.pixelated
        }
    }
}
