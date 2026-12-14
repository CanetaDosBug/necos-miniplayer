import QtQuick

// A speaker button that opens a volume slider (on hover, on click, or always open). It controls
// only the music app (e.g. Spotify) when its audio stream can be found, else the whole system.
// The slider grows over the player in the chosen direction; the wheel works anywhere on it.
ElementBase {
    id: root
    readonly property bool appOnly: v("target") === "app"
    readonly property real level: now ? (appOnly ? now.appVolume : now.volume) : 0.5
    readonly property bool mutedNow: now ? (appOnly ? now.appMuted : now.muted) : false
    readonly property string openMode: v("open")
    readonly property string dir: v("direction")
    readonly property bool horizontal: dir === "left" || dir === "right"
    readonly property real side: Math.min(width, height)
    readonly property real len: v("length")
    property bool pinnedOpen: false // opened by a click
    readonly property bool opened: !editMode && (openMode === "always" || (openMode === "hover" && (hover.hovered || dragging)) || pinnedOpen)
    property bool dragging: false
    property real openT: opened ? 1 : 0
    Behavior on openT { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    function setLevel(f) {
        f = Math.max(0, Math.min(1, f));
        if (appOnly)
            Media.setAppVolume(f);
        else
            Media.setSystemVolume(f);
    }
    function step(delta) { setLevel(level + delta); }

    // The pill that holds the icon and, when open, the slider.
    Rectangle {
        id: pill
        readonly property real extra: (root.len) * root.openT
        x: root.dir === "left" ? root.width - width : 0
        y: root.dir === "up" ? root.height - height : 0
        width: root.horizontal ? root.width + extra : root.width
        height: root.horizontal ? root.height : root.height + extra
        radius: root.side / 2
        color: root.v("bg")
        clip: true

        HoverHandler { id: hover }
        WheelHandler {
            onWheel: (w) => root.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
        }

        // Track + level, in the part of the pill that opened.
        Item {
            id: trackArea
            visible: root.openT > 0.02
            opacity: root.openT
            readonly property real pad: root.side * 0.34
            x: root.dir === "left" ? pad : root.dir === "right" ? root.width : 0
            y: root.dir === "up" ? pad : root.dir === "down" ? root.height : 0
            width: root.horizontal ? Math.max(0, pill.extra - pad) : pill.width
            height: root.horizontal ? pill.height : Math.max(0, pill.extra - pad)
            readonly property real thick: Math.max(3, root.side * 0.14)
            Rectangle {
                anchors.centerIn: parent
                width: root.horizontal ? parent.width : trackArea.thick
                height: root.horizontal ? trackArea.thick : parent.height
                radius: trackArea.thick / 2
                color: root.v("track")
                Rectangle {
                    readonly property real f: root.mutedNow ? 0 : root.level
                    // Horizontal fills from the left; vertical fills from the bottom.
                    width: root.horizontal ? Math.max(height, parent.width * f) : parent.width
                    height: root.horizontal ? parent.height : Math.max(width, parent.height * f)
                    y: root.horizontal ? 0 : parent.height - height
                    radius: trackArea.thick / 2
                    color: root.v("fillColor")
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: !root.editMode
                cursorShape: Qt.PointingHandCursor
                function at(m) { return root.horizontal ? m.x / width : 1 - m.y / height; }
                onPressed: (m) => { root.dragging = true; root.setLevel(at(m)); }
                onPositionChanged: (m) => { if (pressed) root.setLevel(at(m)); }
                onReleased: root.dragging = false
                onCanceled: root.dragging = false
            }
        }

        Icon {
            id: icon
            x: (root.dir === "left" ? pill.width - root.width : 0) + (root.width - width) / 2
            y: (root.dir === "up" ? pill.height - root.height : 0) + (root.height - height) / 2
            width: root.side * root.v("iconScale")
            height: width
            name: root.mutedNow || root.level < 0.01 ? "mute" : root.level < 0.5 ? "voldown" : "volup"
            color: root.v("color")
            MouseArea {
                anchors.fill: parent
                anchors.margins: -(root.side - parent.width) / 2
                enabled: !root.editMode
                cursorShape: Qt.PointingHandCursor
                // Click: open/close (click mode) or mute (other modes).
                onClicked: {
                    if (root.openMode === "click")
                        root.pinnedOpen = !root.pinnedOpen;
                    else if (root.appOnly)
                        Media.toggleAppMute();
                    else
                        Media.toggleMute();
                }
            }
        }
    }
    // Clicked open: closes itself a moment after the mouse leaves.
    Timer {
        interval: 1600
        running: root.pinnedOpen && !hover.hovered && !root.dragging
        onTriggered: root.pinnedOpen = false
    }
}
