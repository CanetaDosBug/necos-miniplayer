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
        : action === "playpause" ? now.playing : false) : false
    readonly property bool highlightOn: on && action !== "playpause"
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
        default: return action;
        }
    }
    readonly property string imageRef: on && raw("imageOn") ? raw("imageOn") : raw("image")
    readonly property real side: Math.min(width, height)

    Rectangle {
        id: bg
        anchors.centerIn: parent
        width: root.style === "circle" ? root.side : root.width
        height: root.style === "circle" ? root.side : root.height
        radius: root.style === "circle" ? width / 2 : root.style === "rounded" ? root.side * root.v("radius") : root.side / 2
        color: root.style === "plain" || root.style === "outline" ? "transparent" : root.v("bg")
        border.width: root.style === "outline" ? Math.max(1.5, root.side * 0.05) : 0
        border.color: root.highlightOn ? root.v("activeColor") : root.v("color")
        scale: ma.pressed ? 0.9 : ma.containsMouse && root.v("hoverGrow") ? 1.08 : 1
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Rectangle { // hover highlight
            anchors.fill: parent
            radius: parent.radius
            color: "white"
            visible: root.style !== "plain" || !root.imageRef
            opacity: ma.pressed ? 0.16 : ma.containsMouse ? 0.1 : 0
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }

        Icon {
            anchors.centerIn: parent
            visible: !root.imageRef
            width: root.side * root.v("iconScale")
            height: width
            name: root.iconName
            color: root.highlightOn ? root.v("activeColor") : root.v("color")
        }
        AnimatedImage {
            anchors.centerIn: parent
            visible: !!root.imageRef
            width: root.side * root.v("iconScale") / 0.55 * 0.9
            height: width
            source: root.imageRef ? root.assetUrl(root.imageRef) : ""
            fillMode: Image.PreserveAspectFit
            playing: root.live
            smooth: !root.v("pixelated")
            mipmap: !root.v("pixelated")
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: !root.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (m) => {
            if (root.v("ripple") && root.now) {
                const p = mapToItem(null, m.x, m.y);
                root.now.rippleRequested(Qt.point(p.x, p.y), root.highlightOn ? root.v("activeColor") : root.v("color"));
            }
        }
        onClicked: {
            if (root.action === "menu" && root.now && !root.editMode) {
                const p = mapToItem(null, width / 2, height);
                root.now.menuRequested(Qt.point(p.x, p.y));
                return;
            }
            root.act(root.action);
        }
    }
}
