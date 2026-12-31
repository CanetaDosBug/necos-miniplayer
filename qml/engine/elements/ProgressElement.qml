import QtQuick
import QtQuick.Shapes

// Song progress (or system volume) in many styles: bar, line, neon, animated wave, ring, dots
// and blocks. Click/drag seeks (or changes the volume); the mouse wheel changes the volume.
ElementBase {
    id: root
    readonly property bool isVolume: v("source") === "volume" || v("source") === "appVolume"
    readonly property bool isAppVolume: v("source") === "appVolume"
    readonly property real frac: isVolume ? (now ? (isAppVolume ? (now.appMuted ? 0 : now.appVolume) : (now.muted ? 0 : now.volume)) : 0)
        : (now && now.length > 0 ? Math.max(0, Math.min(1, now.position / now.length)) : 0)
    readonly property string style: v("style")
    readonly property bool ring: style === "ring"
    readonly property bool linear: ["bar", "line", "glow", "wave"].indexOf(style) >= 0
    // Never thinner than half a pixel: the dots and blocks below are counted from it.
    readonly property real th: Math.max(0.5, ring ? Math.min(v("thickness"), Math.min(width, height) / 2) : Math.min(v("thickness"), height))
    readonly property bool hasKnob: v("knob") && (linear || ring)
    readonly property real knobSize: hasKnob ? Math.max(th * 2.2, 10) * v("knobSize") : 0
    readonly property real trackX: linear ? knobSize / 2 : 0
    readonly property real trackW: Math.max(1, width - trackX * 2)
    readonly property real lineH: style === "line" ? Math.max(1, th / 3) : th

    property bool dragging: false
    property real dragValue: 0
    property real smoothed: frac
    Behavior on smoothed { enabled: !root.dragging; NumberAnimation { duration: 260 } }
    readonly property real shown: dragging ? dragValue : smoothed
    // Whatever follows the song or the volume goes along with the hand.
    function hold(held) {
        if (!now)
            return;
        if (isVolume)
            now.volumeHeld = held;
        else
            now.scrub = held ? dragValue : -1;
    }
    onDraggingChanged: hold(dragging)
    onDragValueChanged: if (dragging) hold(true)
    Component.onDestruction: if (dragging) hold(false)

    property real wavePhase: 0
    NumberAnimation on wavePhase {
        running: root.style === "wave"
        paused: running && !(root.moves && !!root.now && root.now.playing)
        from: 0; to: Math.PI * 2
        duration: 1600
        loops: Animation.Infinite
    }
    property real waveAmp: root.now && root.now.playing ? 1 : 0 // flattens out when paused
    Behavior on waveAmp { NumberAnimation { duration: 400; easing.type: Easing.InOutSine } }

    // ---- bar / line / neon ----
    Rectangle {
        visible: root.linear && root.style !== "wave"
        x: root.trackX; width: root.trackW
        height: root.lineH
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: root.v("track")
    }
    Rectangle { // neon halo
        visible: root.style === "glow"
        x: root.trackX - root.th; width: Math.max(root.th * 3, root.trackW * root.shown + root.th * 2)
        height: root.th * 3.2
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: root.v("color")
        opacity: 0.18
    }
    Rectangle {
        visible: root.linear && root.style !== "wave"
        x: root.trackX
        width: Math.max(height, root.trackW * root.shown)
        height: root.lineH
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: root.v("color") }
            GradientStop { position: 1; color: root.v("color2") }
        }
    }

    // ---- wave (the part already played ripples) ----
    Shape {
        anchors.fill: parent
        visible: root.style === "wave"
        preferredRendererType: Shape.CurveRenderer
        ShapePath { // straight track for what is left
            fillColor: "transparent"
            strokeColor: root.v("track")
            strokeWidth: Math.max(1, root.th * 0.6)
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: root.style !== "wave" ? "" : "M" + (root.trackX + root.trackW * root.shown + root.th) + " " + root.height / 2 + " H" + (root.trackX + root.trackW)
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.v("color")
            strokeWidth: root.th * 0.6
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: {
                    if (root.style !== "wave")
                        return "";
                    const cy = root.height / 2, amp = Math.min(root.height / 2 - root.th * 0.4, root.th * 0.8) * root.waveAmp;
                    const wl = Math.max(8, root.th * 4.5), x0 = root.trackX, x1 = root.trackX + root.trackW * root.shown;
                    let d = "M" + x0 + " " + cy;
                    for (let x = x0 + 2; x <= x1; x += 2)
                        d += " L" + x.toFixed(1) + " " + (cy + Math.sin((x - x0) / wl * Math.PI * 2 - root.wavePhase) * amp).toFixed(1);
                    return d;
                }
            }
        }
    }

    // ---- ring ----
    Shape {
        id: ringShape
        anchors.fill: parent
        visible: root.ring
        preferredRendererType: Shape.CurveRenderer
        readonly property real r: Math.min(root.width, root.height) / 2 - root.th / 2 - root.knobSize / 4
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.v("track")
            strokeWidth: root.th
            PathAngleArc {
                centerX: root.width / 2; centerY: root.height / 2
                radiusX: ringShape.r; radiusY: ringShape.r
                startAngle: -90; sweepAngle: 360
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.v("color")
            strokeWidth: root.th
            // A thick ring (a band more than half as wide as its radius) fills like a pie, with
            // straight ends; a thin one keeps its rounded tip.
            capStyle: root.th > ringShape.r * 0.5 ? ShapePath.FlatCap : ShapePath.RoundCap
            PathAngleArc {
                centerX: root.width / 2; centerY: root.height / 2
                radiusX: ringShape.r; radiusY: ringShape.r
                startAngle: -90; sweepAngle: Math.max(0.5, root.shown * 360)
            }
        }
    }

    // ---- dots / blocks ----
    Row {
        id: dotsRow
        objectName: "dots"
        visible: root.style === "dots" || root.style === "segments"
        anchors.verticalCenter: parent.verticalCenter
        readonly property bool blocks: root.style === "segments"
        readonly property real gap: blocks ? Math.max(1, root.th * 0.3) : root.th * 0.6
        // At most 200 of them, however wide and thin the bar is.
        readonly property int count: Math.max(3, Math.min(200, Math.floor((root.width + gap) / ((blocks ? root.th * 1.2 : root.th) + gap))))
        readonly property real cell: (root.width - gap * (count - 1)) / count
        spacing: gap
        Repeater {
            model: dotsRow.count
            Rectangle {
                required property int index
                width: dotsRow.blocks ? dotsRow.cell : root.th
                height: root.th
                radius: dotsRow.blocks ? Math.min(2, root.th / 4) : root.th / 2
                color: (index + 0.5) / dotsRow.count <= root.shown ? root.v("color") : root.v("track")
            }
        }
    }

    // ---- drag knob ----
    Rectangle {
        visible: root.hasKnob
        width: root.knobSize * (ma.containsMouse || ma.pressed ? 1.15 : 1)
        height: width
        radius: width / 2
        color: root.v("knobColor")
        Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        readonly property real ringR: Math.min(root.width, root.height) / 2 - root.th / 2 - root.knobSize / 4
        readonly property real ang: (root.shown * 360 - 90) * Math.PI / 180
        x: root.ring ? root.width / 2 + Math.cos(ang) * ringR - width / 2 : root.trackX + root.trackW * root.shown - width / 2
        y: root.ring ? root.height / 2 + Math.sin(ang) * ringR - height / 2 : (root.height - height) / 2
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -4
        enabled: !root.editMode && root.v("interactive") && !!root.now && (root.isVolume || root.now.length > 0)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function at(mx, my) {
            const x = mx - 4, y = my - 4;
            if (root.ring) {
                let a = Math.atan2(y - root.height / 2, x - root.width / 2) * 180 / Math.PI + 90;
                if (a < 0) a += 360;
                return a / 360;
            }
            return Math.max(0, Math.min(1, (x - root.trackX) / root.trackW));
        }
        // The wheel nudges it: 5 seconds of the song, or 5% of the volume.
        onWheel: (w) => {
            const up = (w.angleDelta.y || w.angleDelta.x) > 0;
            if (root.isAppVolume)
                Media.changeAppVolume(up ? 0.05 : -0.05);
            else if (root.isVolume)
                Media.changeSystemVolume(up ? 0.05 : -0.05);
            else
                root.now.seek(Math.max(0, Math.min(root.now.length, root.now.position + (up ? 5000 : -5000))));
        }
        function commit(f) {
            if (root.isAppVolume)
                Media.setAppVolume(f);
            else if (root.isVolume)
                Media.setSystemVolume(f);
            else
                root.now.seek(f * root.now.length);
        }
        onPressed: (m) => { root.dragValue = at(m.x, m.y); root.dragging = true; if (root.isVolume) commit(root.dragValue); }
        onPositionChanged: (m) => { if (pressed) { root.dragValue = at(m.x, m.y); if (root.isVolume) commit(root.dragValue); } }
        onReleased: (m) => { commit(at(m.x, m.y)); root.smoothed = at(m.x, m.y); root.dragging = false; root.smoothed = Qt.binding(() => root.frac); }
        onCanceled: { root.dragging = false; }
    }
}
