import QtQuick
import QtQuick.Shapes

// Volume control, in five looks. It controls only the music app (e.g. Spotify) when its audio
// stream can be found, else the whole system. The wheel works on every look.
//   pill    a speaker button whose pill grows into a slider (on hover, on click, or always)
//   bubble  a speaker button that opens a slider in a little card next to it, like a pop-up
//   slider  the speaker and a slider side by side, always there (it fills the element's box)
//   knob    a rotary knob with a level arc, like on a radio or a hi-fi (drag up/down or wheel)
//   bars    a row of rising bars, like a phone's volume (click one, or wheel)
ElementBase {
    id: root
    readonly property bool appOnly: v("target") === "app"
    readonly property real level: now ? (appOnly ? now.appVolume : now.volume) : 0.5
    readonly property bool mutedNow: now ? (appOnly ? now.appMuted : now.muted) : false
    readonly property real shown: mutedNow ? 0 : level
    readonly property string look: v("style")
    readonly property string openMode: v("open")
    readonly property string dir: v("direction")
    readonly property bool horizontal: dir === "left" || dir === "right"
    readonly property real side: Math.min(width, height)
    readonly property real len: v("length")
    readonly property color iconColor: v("color")
    readonly property color fillColor: v("fillColor")
    readonly property color trackColor: v("track")
    readonly property color bgColor: v("bg")
    readonly property string iconName: mutedNow || level < 0.01 ? "mute" : level < 0.5 ? "voldown" : "volup"
    property bool pinnedOpen: false // opened by a click
    // The open slider reaches outside the element's box: the mouse over it counts as "over".
    property bool popupHovered: false
    readonly property bool hoverOpen: openMode === "hover" && (hoverArea.hovered || popupHovered || dragging)
    readonly property bool opened: !editMode && (openMode === "always" || hoverOpen || pinnedOpen)
    property bool dragging: false
    // Whatever follows the volume (a knob made of a picture) goes along with the hand.
    onDraggingChanged: if (now) now.volumeHeld = dragging
    Component.onDestruction: if (dragging && now) now.volumeHeld = false
    property real openT: opened ? 1 : 0
    // Its slider pops out of the element: the renderer lifts it over the other layers meanwhile.
    readonly property bool popupOpen: openT > 0 && (look === "pill" || look === "bubble")
    Behavior on openT { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    function setLevel(f) {
        f = Math.max(0, Math.min(1, f));
        if (appOnly)
            Media.setAppVolume(f);
        else
            Media.setSystemVolume(f);
    }
    function step(delta) { setLevel(level + delta); }
    function toggleMute() {
        if (appOnly)
            Media.toggleAppMute();
        else
            Media.toggleMute();
    }

    HoverHandler { id: hoverArea }
    WheelHandler {
        enabled: !root.editMode
        onWheel: (w) => root.step((w.angleDelta.y || w.angleDelta.x) > 0 ? 0.05 : -0.05)
    }

    // A slider track (horizontal or vertical) that sets the level where it is pressed.
    component Track: Item {
        id: track
        property Item owner
        property bool vertical: false
        readonly property real thick: Math.max(3, Math.min(owner.side * 0.16, 8))
        Rectangle {
            anchors.centerIn: parent
            width: track.vertical ? track.thick : parent.width
            height: track.vertical ? parent.height : track.thick
            radius: track.thick / 2
            color: track.owner.trackColor
            Rectangle {
                width: track.vertical ? parent.width : Math.max(height, parent.width * track.owner.shown)
                height: track.vertical ? Math.max(width, parent.height * track.owner.shown) : parent.height
                y: track.vertical ? parent.height - height : 0
                radius: track.thick / 2
                color: track.owner.fillColor
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: !track.owner.editMode
            cursorShape: Qt.PointingHandCursor
            function at(m) { return track.vertical ? 1 - m.y / height : m.x / width; }
            onPressed: (m) => { track.owner.dragging = true; track.owner.setLevel(at(m)); }
            onPositionChanged: (m) => { if (pressed) track.owner.setLevel(at(m)); }
            onReleased: track.owner.dragging = false
            onCanceled: track.owner.dragging = false
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.look === "slider" ? sliderLook : root.look === "knob" ? knobLook
                       : root.look === "bars" ? barsLook : root.look === "bubble" ? bubbleLook : pillLook
    }

    // ---- pill: the button grows into a slider ----
    Component {
        id: pillLook
        Item {
            Rectangle {
                id: pill
                readonly property real extra: root.len * root.openT
                x: root.dir === "left" ? root.width - width : 0
                y: root.dir === "up" ? root.height - height : 0
                width: root.horizontal ? root.width + extra : root.width
                height: root.horizontal ? root.height : root.height + extra
                radius: root.side / 2
                color: root.bgColor
                clip: true
                HoverHandler { onHoveredChanged: root.popupHovered = hovered }
                Track {
                    owner: root
                    vertical: !root.horizontal
                    visible: root.openT > 0.02
                    opacity: root.openT
                    readonly property real pad: root.side * 0.34
                    x: root.dir === "left" ? pad : root.dir === "right" ? root.width : 0
                    y: root.dir === "up" ? pad : root.dir === "down" ? root.height : 0
                    width: root.horizontal ? Math.max(0, pill.extra - pad) : pill.width
                    height: root.horizontal ? pill.height : Math.max(0, pill.extra - pad)
                }
                Icon {
                    x: (root.dir === "left" ? pill.width - root.width : 0) + (root.width - width) / 2
                    y: (root.dir === "up" ? pill.height - root.height : 0) + (root.height - height) / 2
                    width: root.side * root.v("iconScale")
                    height: width
                    name: root.iconName
                    color: root.iconColor
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -(root.side - parent.width) / 2
                        enabled: !root.editMode
                        cursorShape: Qt.PointingHandCursor
                        // Click: open/close (click mode) or mute (other modes).
                        onClicked: root.openMode === "click" ? root.pinnedOpen = !root.pinnedOpen : root.toggleMute()
                    }
                }
            }
        }
    }

    // ---- bubble: a little card with the slider pops up next to the button ----
    Component {
        id: bubbleLook
        Item {
            Rectangle {
                anchors.fill: parent
                radius: root.side / 2
                color: root.bgColor
                Icon {
                    anchors.centerIn: parent
                    width: root.side * root.v("iconScale")
                    height: width
                    name: root.iconName
                    color: root.iconColor
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.editMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openMode === "click" ? root.pinnedOpen = !root.pinnedOpen : root.toggleMute()
                }
            }
            Rectangle { // soft shadow under the card, so it reads as floating over the player
                visible: card.visible
                opacity: 0.28 * root.openT
                x: card.x - 1
                y: card.y + 2
                width: card.width + 2
                height: card.height + 2
                scale: card.scale
                transformOrigin: card.transformOrigin
                radius: card.radius + 1
                color: "black"
            }
            Rectangle {
                id: card
                readonly property real gap: 6
                readonly property real thickness: Math.max(26, root.side)
                visible: root.openT > 0.02
                opacity: root.openT
                scale: 0.85 + 0.15 * root.openT
                transformOrigin: root.dir === "up" ? Item.Bottom : root.dir === "down" ? Item.Top : root.dir === "left" ? Item.Right : Item.Left
                width: root.horizontal ? root.len : thickness
                height: root.horizontal ? thickness : root.len
                x: root.dir === "left" ? -width - gap : root.dir === "right" ? root.width + gap : (root.width - width) / 2
                y: root.dir === "up" ? -height - gap : root.dir === "down" ? root.height + gap : (root.height - height) / 2
                radius: Math.min(width, height) / 2
                color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, Math.max(0.85, root.bgColor.a))
                border.color: Qt.rgba(1, 1, 1, 0.18)
                // Keeps the card open while the mouse is on it.
                HoverHandler { onHoveredChanged: root.popupHovered = hovered }
                Track {
                    owner: root
                    vertical: !root.horizontal
                    anchors.fill: parent
                    anchors.margins: Math.min(parent.width, parent.height) * 0.36
                }
            }
        }
    }

    // ---- slider: the speaker and a slider, side by side, always there ----
    Component {
        id: sliderLook
        Item {
            readonly property bool vertical: root.height > root.width
            Icon {
                id: speaker
                width: Math.min(root.width, root.height) * root.v("iconScale") * 1.4
                height: width
                x: parent.vertical ? (root.width - width) / 2 : root.dir === "left" ? root.width - width : 0
                y: parent.vertical ? root.height - height : (root.height - height) / 2
                name: root.iconName
                color: root.iconColor
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    enabled: !root.editMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleMute()
                }
            }
            Track {
                owner: root
                vertical: parent.vertical
                x: parent.vertical ? 0 : root.dir === "left" ? 0 : speaker.width + 6
                y: 0
                width: parent.vertical ? root.width : root.width - speaker.width - 6
                height: parent.vertical ? root.height - speaker.height - 6 : root.height
            }
        }
    }

    // ---- knob: a rotary knob ----
    Component {
        id: knobLook
        Item {
            id: knob
            readonly property real d: Math.min(root.width, root.height)
            readonly property real angle: -135 + 270 * root.shown
            readonly property string picture: root.assetUrl(root.raw("image"))
            Image { // a knob of the player's own: the picture itself turns
                anchors.fill: parent
                visible: knob.picture !== ""
                source: knob.picture
                fillMode: Image.PreserveAspectFit
                mipmap: true
                rotation: knob.angle
                Behavior on rotation { enabled: !root.dragging; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            }
            Shape { // the level arc around the knob
                visible: knob.picture === ""
                anchors.centerIn: parent
                width: knob.d
                height: knob.d
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.trackColor
                    strokeWidth: Math.max(2, knob.d * 0.07)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: knob.d / 2; centerY: knob.d / 2; radiusX: knob.d / 2 - knob.d * 0.05; radiusY: radiusX; startAngle: 135; sweepAngle: 270 }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.fillColor
                    strokeWidth: Math.max(2, knob.d * 0.07)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: knob.d / 2; centerY: knob.d / 2; radiusX: knob.d / 2 - knob.d * 0.05; radiusY: radiusX; startAngle: 135; sweepAngle: Math.max(0.5, 270 * root.shown) }
                }
            }
            Rectangle { // the knob itself: lit from above, it does not turn
                visible: knob.picture === ""
                anchors.centerIn: parent
                width: knob.d * 0.7
                height: width
                radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.lighter(root.bgColor, 1.35) }
                    GradientStop { position: 1; color: root.bgColor }
                }
                border.color: Qt.rgba(0, 0, 0, 0.35)
                Item { // its pointer turns with the level
                    anchors.fill: parent
                    rotation: knob.angle
                    Rectangle {
                        width: Math.max(2, parent.width * 0.09)
                        height: parent.height * 0.32
                        radius: width / 2
                        x: (parent.width - width) / 2
                        y: parent.height * 0.08
                        color: root.iconColor
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: !root.editMode
                cursorShape: Qt.SizeVerCursor
                property real startY
                property real startLevel
                onPressed: (m) => { startY = m.y; startLevel = root.level; root.dragging = true; }
                onPositionChanged: (m) => { if (pressed) root.setLevel(startLevel + (startY - m.y) / Math.max(60, knob.d * 2.5)); }
                onReleased: root.dragging = false
                onCanceled: root.dragging = false
                onDoubleClicked: root.toggleMute()
            }
        }
    }

    // ---- bars: rising bars, click one ----
    Component {
        id: barsLook
        Row {
            id: bars
            readonly property int count: Math.max(3, Math.min(16, Math.round(root.v("steps"))))
            spacing: Math.max(1, root.width / count * 0.25)
            Repeater {
                model: bars.count
                Rectangle {
                    required property int index
                    readonly property real lit: (index + 1) / bars.count <= root.shown + 0.001 ? 1 : 0
                    width: (root.width - bars.spacing * (bars.count - 1)) / bars.count
                    height: root.height * (0.3 + 0.7 * (index + 1) / bars.count)
                    y: root.height - height
                    radius: Math.min(width / 2, root.v("barRadius"))
                    color: lit ? root.fillColor : root.trackColor
                    Behavior on color { ColorAnimation { duration: 120 } }
                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -(root.height - parent.height)
                        enabled: !root.editMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setLevel(index === 0 && root.shown <= 1 / bars.count + 0.001 ? 0 : (index + 1) / bars.count)
                    }
                }
            }
        }
    }

    // Clicked open: closes itself a moment after the mouse leaves.
    Timer {
        interval: 1600
        running: root.pinnedOpen && !hoverArea.hovered && !root.popupHovered && !root.dragging
        onTriggered: root.pinnedOpen = false
    }
}
