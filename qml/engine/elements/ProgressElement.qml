import QtQuick
import QtQuick.Shapes

// Song progress (or system volume) in many styles: bar, line, neon, animated wave, ring, dots
// and blocks. Click/drag seeks (or changes the volume); the mouse wheel changes the volume.
// The line may sit on an edge of its box: thin, flush with the side of the player, and still with
// the whole box to click on.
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
    readonly property bool square: v("ends") === "square"
    readonly property string edge: ring ? "center" : v("edge")

    // Where something h tall goes to sit where the line does. In the middle, on whole pixels, like
    // the anchors do it: a line one pixel thick never turns into two gray ones.
    function middle(h) { const n = Math.floor(h); return n % 2 ? (n + 1) / 2 : h / 2; }
    function lineTop(h) { return edge === "top" ? 0 : edge === "bottom" ? height - h : middle(height) - middle(h); }
    // The wave needs room to swing: on an edge, its crests are what touches it.
    readonly property real waveSwing: Math.min(height / 2 - th * 0.4, th * 0.8)
    readonly property real waveY: edge === "top" ? waveSwing + th * 0.3 : edge === "bottom" ? height - waveSwing - th * 0.3 : height / 2
    readonly property real lineMid: style === "wave" ? waveY : edge === "center" ? height / 2 : lineTop(lineH) + lineH / 2

    property bool dragging: false
    property real dragValue: 0
    property real smoothed: 0
    readonly property real shown: dragging ? dragValue : smoothed

    // The song's time comes four times a second. In between the bar goes on, but only by steps you
    // could tell apart (about a third of a pixel of the screen, or the next dot): at rest it is
    // drawn a few times a second instead of sixty. Jumps (a click, a new song, the volume) are
    // eased, like what "follows the song"; and it goes straight there while a hand moves it, with
    // "Reduce motion", and while it can't be seen.
    readonly property real stepCount: ring ? ringShape.r * 2 * Math.PI * texScale * 3 : linear ? trackW * texScale * 3 : dotsRow.count
    property bool placed: false // (nothing eases in when the player opens)
    function go() {
        const way = frac - smoothed, steps = Math.abs(way) * stepCount;
        ease.stop();
        walk.stop();
        if (!placed || steps < 1.5 || dragging || !visible || !live || (now && now.reduceMotion)) {
            smoothed = frac;
        } else if (way > 0 && !isVolume && now.playing && way * now.length < 1000) {
            walk.left = Math.min(15, Math.round(steps));
            walk.interval = 250 / walk.left;
            walk.step();
            walk.start();
        } else {
            ease.to = frac;
            ease.start();
        }
    }
    onFracChanged: go()
    Component.onCompleted: { smoothed = frac; placed = true; }
    NumberAnimation { id: ease; target: root; property: "smoothed"; duration: 260; easing.type: Easing.OutCubic }
    Timer {
        id: walk
        property int left: 0
        function step() {
            root.smoothed += (root.frac - root.smoothed) / left;
            if (--left < 1)
                stop();
        }
        repeat: true
        onTriggered: step()
    }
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
        objectName: "track"
        x: root.trackX; width: root.trackW
        y: root.lineTop(height)
        height: root.lineH
        radius: root.square ? 0 : height / 2
        color: root.v("track")
    }
    Rectangle { // neon halo
        visible: root.style === "glow"
        x: root.trackX - root.th; width: Math.max(root.th * 3, root.trackW * root.shown + root.th * 2)
        height: root.th * 3.2
        y: root.lineTop(root.lineH) + (root.lineH - height) / 2 // around the line, wherever it is
        radius: root.square ? 0 : height / 2
        color: root.v("color")
        opacity: 0.18
    }
    Rectangle {
        visible: root.linear && root.style !== "wave"
        objectName: "played"
        x: root.trackX
        // (round ends need room for themselves; cut straight, the start of the song is really empty)
        width: Math.max(root.square ? 0 : height, root.trackW * root.shown)
        y: root.lineTop(height)
        height: root.lineH
        radius: root.square ? 0 : height / 2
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
            capStyle: root.square ? ShapePath.FlatCap : ShapePath.RoundCap
            PathSvg { // (the gap before it looks the same with and without round ends)
                path: root.style !== "wave" ? "" : "M" + (root.trackX + root.trackW * root.shown + root.th * (root.square ? 0.4 : 1)) + " " + root.waveY + " H" + (root.trackX + root.trackW)
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.v("color")
            strokeWidth: root.th * 0.6
            capStyle: root.square ? ShapePath.FlatCap : ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: {
                    if (root.style !== "wave")
                        return "";
                    const cy = root.waveY, amp = root.waveSwing * root.waveAmp;
                    const wl = Math.max(8, root.th * 4.5), x0 = root.trackX, x1 = root.trackX + root.trackW * root.shown;
                    let d = "";
                    for (let x = x0; x <= x1; x += 2)
                        d += (d ? " L" : "M") + x.toFixed(1) + " " + (cy + Math.sin((x - x0) / wl * Math.PI * 2 - root.wavePhase) * amp).toFixed(1);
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
            // straight ends; a thin one keeps its rounded tip, unless it was asked for straight ones.
            capStyle: root.square || root.th > ringShape.r * 0.5 ? ShapePath.FlatCap : ShapePath.RoundCap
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
        y: root.lineTop(root.th)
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
                radius: !dotsRow.blocks ? root.th / 2 : root.square ? 0 : Math.min(2, root.th / 4)
                color: (index + 0.5) / dotsRow.count <= root.shown ? root.v("color") : root.v("track")
            }
        }
    }

    // ---- drag knob ----
    Rectangle {
        objectName: "knob"
        visible: root.hasKnob
        width: root.knobSize * (ma.containsMouse || ma.pressed ? 1.15 : 1)
        height: width
        radius: width / 2
        color: root.v("knobColor")
        Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        readonly property real ringR: Math.min(root.width, root.height) / 2 - root.th / 2 - root.knobSize / 4
        readonly property real ang: (root.shown * 360 - 90) * Math.PI / 180
        x: root.ring ? root.width / 2 + Math.cos(ang) * ringR - width / 2 : root.trackX + root.trackW * root.shown - width / 2
        // On an edge it stays whole: it stands on the line instead of hanging over the side.
        y: root.ring ? root.height / 2 + Math.sin(ang) * ringR - height / 2
         : root.edge === "top" ? Math.max(0, root.lineMid - height / 2)
         : root.edge === "bottom" ? Math.min(root.height - height, root.lineMid - height / 2)
         : (root.height - height) / 2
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
        onReleased: (m) => { const to = at(m.x, m.y); commit(to); root.smoothed = to; root.dragging = false; root.go(); }
        onCanceled: { root.dragging = false; }
    }
}
