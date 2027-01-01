import QtQuick
import "Schema.js" as Schema

// Image / GIF / sticker: your files (PNG, animated GIF, WebP, SVG) or built-in stickers.
// Remove a background color, shift hues on the beat, keep pixel art sharp, use it as a
// 9-slice frame, tile it (still or sliding along), print it like a newspaper, and make the GIF
// animate only while the music plays.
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

    // ---- tiles at a height of their own, or sliding along (clouds, a road, a chequered floor) ----
    readonly property bool strip: fit === "tile" && !builtin && (v("tileHeight") > 0 || v("scrollX") !== 0 || v("scrollY") !== 0)
    readonly property Item picture: isSvg ? drawing : anim
    readonly property real tileK: strip && v("tileHeight") > 0 && picture.implicitHeight > 0 ? v("tileHeight") / picture.implicitHeight : 1
    readonly property bool sliding: moves && (v("scrollWhen") === "always" || (!!now && now.playing))
    // How far it has slid, in tiles: after a whole one it looks the same again. Pausing keeps the place.
    property real slideX: 0
    property real slideY: 0
    FrameAnimation {
        running: root.visible && root.strip && root.sliding && (root.v("scrollX") !== 0 || root.v("scrollY") !== 0)
        onTriggered: {
            const step = Math.min(0.1, frameTime) / root.tileK;
            const x = root.slideX + root.v("scrollX") * step / Math.max(1, root.picture.implicitWidth);
            const y = root.slideY + root.v("scrollY") * step / Math.max(1, root.picture.implicitHeight);
            root.slideX = x - Math.floor(x);
            root.slideY = y - Math.floor(y);
        }
    }
    // Pixel art moves by whole pixels of its own, the rest by quarters of a pixel of the screen
    // (smaller steps can't be seen, and drawing them would cost a slow cloud 60 pictures a second).
    readonly property real slideStep: pixelated ? 1 : 0.25 / (tileK * texScale)
    function slid(part, size) { return (Math.round(part * size / slideStep) * slideStep - size) * tileK; }
    readonly property real stripX: strip ? slid(slideX, picture.implicitWidth) : 0
    readonly property real stripY: strip ? slid(slideY, picture.implicitHeight) : 0

    readonly property bool printing: canShade && !builtin && Schema.looks.indexOf(v("look")) >= 0

    Item {
        id: printed
        anchors.fill: parent
        layer.enabled: root.printing
        layer.smooth: true
        layer.mipmap: true
        layer.textureSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
        layer.effect: PrintFx {
            look: root.v("look")
            ink: root.v("ink")
            paper: root.v("paper")
            cell: root.v("cell")
            degrees: root.v("angle")
            contrast: root.v("contrast")
            levels: root.v("levels")
            texels: root.texScale
        }

        Item {
            id: box
            anchors.fill: parent
            clip: root.strip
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
                x: root.stripX
                y: root.stripY
                width: root.strip ? parent.width / root.tileK + implicitWidth : parent.width
                height: root.strip ? parent.height / root.tileK + implicitHeight : parent.height
                transformOrigin: Item.TopLeft
                scale: root.tileK
                horizontalAlignment: root.strip ? Image.AlignLeft : Image.AlignHCenter
                verticalAlignment: root.strip ? Image.AlignTop : Image.AlignVCenter
                visible: !root.builtin && !root.isSvg && root.fit !== "nineslice"
                source: visible ? root.url : ""
                fillMode: root.fit === "cover" ? Image.PreserveAspectCrop : root.fit === "stretch" ? Image.Stretch
                        : root.fit === "tile" ? Image.Tile : Image.PreserveAspectFit
                playing: root.animating && frameCount > 1
                speed: root.v("gifSpeed") * (root.v("gifBeat") ? 0.45 + Audio.level * 1.8 : 1)
                smooth: !root.pixelated
                mipmap: !root.pixelated && (root.fit !== "tile" || root.strip)
                cache: true
            }
            Image {
                id: drawing
                x: root.stripX
                y: root.stripY
                width: root.strip ? parent.width / root.tileK + implicitWidth : parent.width
                height: root.strip ? parent.height / root.tileK + implicitHeight : parent.height
                transformOrigin: Item.TopLeft
                scale: root.tileK
                horizontalAlignment: anim.horizontalAlignment
                verticalAlignment: anim.verticalAlignment
                visible: !root.builtin && root.isSvg && root.fit !== "nineslice"
                source: visible ? root.url : ""
                fillMode: anim.fillMode
                sourceSize: root.strip ? Qt.size(0, Math.ceil(root.v("tileHeight") * root.texScale))
                                       : Qt.size(Math.ceil(parent.width * root.texScale), Math.ceil(parent.height * root.texScale))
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

    // In the editor, an element without an image yet shows where it is (nothing on the real player).
    Rectangle {
        anchors.fill: parent
        visible: root.editMode && root.src === ""
        color: "#1f808080"
        border.width: 1 / Math.max(0.25, root.pixelScale)
        border.color: "#a0808080"
        Icon {
            anchors.centerIn: parent
            width: Math.min(28, parent.width / 2, parent.height / 2)
            height: width
            name: "image"
            color: "#c0909090"
        }
    }
}
