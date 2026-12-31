import QtQuick

// A media button (play/pause, next, shuffle, volume…) drawn as a vector icon or your own image.

ElementBase {
    id: root
    readonly property string action: v("action")
    readonly property string style: v("style")
    readonly property bool on: now ? (action === "shuffle" ? now.shuffle
        : action === "repeat" ? now.loopStatus !== "None"
        : action === "mute" ? now.muted
        : action === "like" ? now.liked
        : action === "sleep" ? now.sleepMinutes > 0
        : action === "playpause" ? now.playing : false) : false
    readonly property bool highlightOn: on && action !== "playpause"
    // Shuffle / repeat with a music app that won't take them (a browser without the extension):
    // shown faded, and a click explains why instead of seeming to work.
    readonly property bool unavailable: !!now && !editMode && ((action === "shuffle" && !now.canShuffle) || (action === "repeat" && !now.canLoop))
    opacity: unavailable ? 0.4 : 1
    readonly property string iconName: {
        const chosen = v("icon");
        if (chosen && chosen !== "auto")
            return chosen;
        switch (action) {
        case "playpause": return now && now.playing ? "pause" : "play";
        case "repeat": return now && now.loopStatus === "Track" ? "repeat1" : "repeat";
        case "mute": return now && now.muted ? "mute" : "volup";
        case "like": return now && now.liked ? "heart" : "heartOutline";
        case "menu": return "more";
        case "collapse": return "minimize";
        case "hide": return "eyeoff";
        case "sleep": return "moon";
        default: return action;
        }
    }
    readonly property string imageRef: on && raw("imageOn") ? raw("imageOn") : raw("image")
    readonly property bool pressedImage: !!imageRef && ma.pressed && down.status === Image.Ready
    // A picture of a whole button fills its box; with an icon size below 1 it sits inside, like an icon.
    readonly property bool wholeImage: style === "plain" && v("iconScale") === 1
    component Picture: AnimatedImage {
        anchors.centerIn: parent
        width: root.wholeImage ? root.width : root.side * root.v("iconScale") / 0.55 * 0.9
        height: root.wholeImage ? root.height : width
        fillMode: root.wholeImage ? Image.Stretch : Image.PreserveAspectFit
        playing: visible && root.live
        smooth: !root.v("pixelated")
        mipmap: !root.v("pixelated")
    }
    readonly property real side: Math.min(width, height)
    readonly property bool glossy: style === "glossy"
    readonly property bool round: style === "circle" || glossy

    // ---- press and hover animations ----
    readonly property string pressKind: v("press")
    readonly property string hoverKind: raw("hoverGrow") === false ? "none" : v("hover")
    property real pressT: 1
    NumberAnimation { id: pressAnim; target: root; property: "pressT"; from: 0; to: 1; duration: 420 }
    readonly property real pressScale: {
        const t = pressT;
        if (pressKind === "squish") return ma.pressed ? 0.88 : 1;
        if (t >= 1) return 1;
        if (pressKind === "bounce") return 1 - 0.16 * Math.sin(t * Math.PI * 2.5) * (1 - t);
        if (pressKind === "pop") return 1 + 0.24 * Math.sin(Math.PI * t) * (1 - t * 0.5);
        return 1;
    }
    readonly property real jelly: pressKind === "jelly" && pressT < 1 ? 0.16 * Math.sin(pressT * Math.PI * 4) * (1 - pressT) : 0
    readonly property real iconSpin: pressKind === "spin" && pressT < 1 ? 360 * (1 - Math.pow(1 - pressT, 3)) : 0
    readonly property bool hot: ma.containsMouse && !editMode
    readonly property real hoverScale: hot && hoverKind === "grow" ? 1.08 : hot && hoverKind === "lift" ? 1.04 : 1

    Rectangle {
        id: bg
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.hot && root.hoverKind === "lift" ? -2 : 0
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        width: root.round ? root.side : root.width
        height: root.round ? root.side : root.height
        radius: root.round ? width / 2 : root.style === "rounded" ? root.side * root.v("radius") : root.side / 2
        color: root.style === "plain" || root.style === "outline" ? "transparent" : root.v("bg")
        border.width: root.style === "outline" ? Math.max(1.5, root.side * 0.05) : root.glossy ? Math.max(1, root.side * 0.03) : 0
        border.color: root.glossy ? Qt.darker(root.v("bg"), 1.6) : root.highlightOn ? root.v("activeColor") : root.v("color")
        scale: root.pressScale * root.hoverScale
        Behavior on scale { enabled: root.pressKind === "squish" || root.pressT >= 1; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        transform: Scale { origin.x: bg.width / 2; origin.y: bg.height / 2; xScale: 1 + root.jelly; yScale: 1 - root.jelly }
        // Glass and depth: the glossy style has them built in; any style can ask for them.
        readonly property var material: root.glossy
            ? { gloss: root.v("gloss") > 0 ? root.v("gloss") : 0.85, glossSize: 0.5, bevel: 0.45, bevelSize: Math.max(2, root.side * 0.12),
                bevelStyle: "soft", innerGlow: 0.35 }
            : { gloss: root.v("gloss"), glossSize: 0.5, bevel: root.v("bevel"), bevelSize: Math.max(1, root.side * 0.1),
                bevelStyle: root.v("bevelStyle"), innerGlow: 0 }
        layer.enabled: root.canShade && root.style !== "plain" && (root.glossy || root.v("gloss") > 0 || root.v("bevel") > 0)
        layer.textureSize: Qt.size(Math.ceil(width * root.texScale), Math.ceil(height * root.texScale))
        layer.smooth: true
        layer.effect: MaterialFx { props: bg.material; texScale: root.texScale }

        Rectangle { // hover highlight
            anchors.fill: parent
            radius: parent.radius
            color: "white"
            visible: root.style !== "plain" || !root.imageRef
            opacity: ma.pressed ? 0.16 : root.hot ? (root.hoverKind === "glow" ? 0.24 : root.hoverKind === "none" ? 0 : 0.1) : 0
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }

        Icon {
            anchors.centerIn: parent
            rotation: root.iconSpin
            visible: !root.imageRef
            width: root.side * root.v("iconScale")
            height: width
            name: root.iconName
            color: root.highlightOn ? root.v("activeColor") : root.v("color")
        }
        Picture {
            visible: !!root.imageRef && !root.pressedImage
            source: root.imageRef ? root.assetUrl(root.imageRef) : ""
        }
        Picture { // loaded beforehand: it shows the moment the button goes down
            id: down
            visible: root.pressedImage
            source: root.imageRef ? root.assetUrl(root.raw("imageDown")) : ""
        }
    }

    // Sleep timer: the minutes left, in a little badge.
    Rectangle {
        visible: root.action === "sleep" && !!root.now && root.now.sleepMinutes > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: -2
        width: Math.max(height, badge.implicitWidth + 6)
        height: Math.max(11, root.side * 0.42)
        radius: height / 2
        color: root.v("activeColor")
        Text {
            id: badge
            anchors.centerIn: parent
            text: root.now ? root.now.sleepMinutes : ""
            font.pixelSize: parent.height * 0.7
            font.weight: Font.Bold
            color: "white"
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: !root.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (m) => {
            if (root.pressKind !== "squish" && root.pressKind !== "none") {
                root.pressT = 0;
                pressAnim.restart();
            }
            if (root.v("ripple") && root.now) {
                const p = mapToItem(null, m.x, m.y);
                root.now.rippleRequested(Qt.point(p.x, p.y), root.highlightOn ? root.v("activeColor") : root.v("color"));
            }
        }
        onClicked: {
            if (root.unavailable) {
                root.now.hintRequested(root.now.unavailableHint(root.action));
                return;
            }
            if (root.action === "menu" && root.now && !root.editMode) {
                const p = mapToItem(null, width / 2, height);
                root.now.menuRequested(Qt.point(p.x, p.y));
                return;
            }
            root.act(root.action);
        }
    }
}
