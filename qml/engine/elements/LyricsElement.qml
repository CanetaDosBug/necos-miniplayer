import QtQuick

// Lyrics: the line being sung (alone, or between the one before and the next), following the
// song. Every line is a regular text element, so it changes with the same transitions texts
// have; "light up the words" paints the sung part of the line in another color as it goes.
ElementBase {
    id: root

    readonly property bool three: String(raw("lines")) === "3"
    readonly property bool realLyrics: !!now && now.lyricsAvailable
    // A gallery card has no lyrics to show without music: it shows the sample lines.
    readonly property bool sample: preview && !realLyrics && !!now
    readonly property bool showing: realLyrics || sample
    readonly property string previousLine: !showing ? "" : sample ? now.demoLyricPrevious : now.lyricPrevious
    readonly property string nextLine: !showing ? "" : sample ? now.demoLyricNext : now.lyricNext
    // An instrumental part (or the intro) shows a note instead of nothing.
    readonly property string currentLine: !showing ? "" : (sample ? now.demoLyricCurrent : now.lyricCurrent) || "♪"

    // Only in the editor: why it is empty. The player itself stays quiet.
    readonly property string hint: {
        if (!editMode || realLyrics || !now)
            return "";
        if (!Lyrics.online)
            return qsTr("Lyrics are off. Turn on “Fetch lyrics online” in Settings → Music.");
        if (Lyrics.status === "loading")
            return qsTr("Looking for the lyrics…");
        if (Lyrics.status === "plain")
            return qsTr("This song only has lyrics without timing.");
        if (Lyrics.status === "instrumental")
            return qsTr("This song is instrumental.");
        if (Lyrics.status === "error")
            return qsTr("Couldn't reach lrclib.net. Lyrics come back with the next song.");
        if (Lyrics.status === "notfound")
            return qsTr("No synced lyrics found for this song.");
        return qsTr("The lyrics of the song that plays show up here.");
    }

    // The player on screen with lyrics turned off: one faint line saying how to get them, instead
    // of an empty space.
    readonly property bool offHint: !editMode && !preview && !realLyrics && !!now && Lyrics.status === "off"

    // ---- sizes: the line being sung, and smaller ones around it ----
    readonly property real mainSize: Math.max(1, Math.min(400, v("size")))
    readonly property real otherSize: Math.max(1, mainSize * Math.max(0.1, Math.min(2, v("otherScale"))))
    readonly property real mainH: Math.ceil(mainSize * 1.4)
    readonly property real otherH: Math.ceil(otherSize * 1.4)
    readonly property real gap: Math.round(mainSize * 0.25)
    readonly property real blockH: three ? mainH + 2 * (otherH + gap) : mainH
    readonly property real blockTop: Math.round((height - blockH) / 2)

    // Each line is a text element: these are their settings.
    function line(text, size, color, transition) {
        return { type: "text", props: {
            text: text.replace(/\{/g, "{​"), // a line is never a {token}
            font: raw("font"), size: size, color: color, weight: raw("weight"), italic: raw("italic"),
            align: raw("align"), overflow: raw("overflow"), transition: transition, transitionTime: raw("transitionTime"),
            outline: raw("outline"), outlineColor: raw("outlineColor")
        } };
    }

    component Line: TextElement {
        width: root.width
        now: root.now
        assets: root.assets
        editMode: root.editMode
        live: root.live
        pixelScale: root.pixelScale
        steady: root.steady
        preview: root.preview
    }

    Line {
        visible: root.three
        y: root.blockTop
        height: root.otherH
        el: root.line(root.previousLine, root.otherSize, root.raw("otherColor"), root.raw("transition"))
    }
    Line {
        id: current
        y: root.three ? root.blockTop + root.otherH + root.gap : root.blockTop
        height: root.mainH
        el: root.line(root.currentLine, root.mainSize, root.raw("color"), root.raw("transition"))
    }
    Line {
        visible: root.three
        y: root.blockTop + root.otherH + root.gap + root.mainH + root.gap
        height: root.otherH
        el: root.line(root.nextLine, root.otherSize, root.raw("otherColor"), root.raw("transition"))
    }

    // ---- "light up the words": the sung part of the line, in its own color ----
    readonly property bool karaoke: !!raw("karaoke") && showing && currentLine !== "♪"
    readonly property real goal: {
        if (!karaoke || !now || sample)
            return sample ? 0.45 : 0;
        const span = Math.max(1, now.lyricEnd - now.lyricStart);
        return Math.max(0, Math.min(1, (now.position - now.lyricStart) / span));
    }
    // Position updates come a few times a second: the light glides between them.
    property real progress: 0
    onGoalChanged: {
        if (goal < progress || !live) {
            sweep.stop();
            progress = goal;
        } else {
            sweep.to = goal;
            sweep.restart();
        }
    }
    NumberAnimation { id: sweep; target: root; property: "progress"; duration: 260 }
    readonly property real textLeft: {
        const free = Math.max(0, width - current.textWidth);
        const a = raw("align");
        return a === "center" ? free / 2 : a === "right" ? free : 0;
    }
    Item {
        visible: root.karaoke && !current.moving
        x: 0
        y: current.y
        width: Math.max(0, root.textLeft + current.textWidth * root.progress)
        height: current.height
        clip: true
        Line {
            height: parent.height
            el: root.line(root.currentLine, root.mainSize, root.raw("karaokeColor"), "none")
        }
    }

    Line { // lyrics are off
        visible: root.offHint
        opacity: 0.8 // (in the dimmer color of the lines around)
        y: Math.round((root.height - height) / 2)
        height: Math.ceil(Math.max(9, Math.min(root.mainSize * 0.7, 16)) * 1.4)
        el: { const l = root.line("♪ " + qsTr("Turn on lyrics in Settings"), Math.max(9, Math.min(root.mainSize * 0.7, 16)), root.raw("otherColor"), "none");
              l.props.overflow = "shrink"; return l; }
    }

    Text { // the editor's hint
        visible: root.hint !== ""
        anchors.fill: parent
        anchors.margins: 4
        text: root.hint
        color: "#ccffffff"
        style: Text.Outline
        styleColor: "#80000000"
        font.pixelSize: Math.max(10, Math.min(14, root.height / 5))
        font.italic: true
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
