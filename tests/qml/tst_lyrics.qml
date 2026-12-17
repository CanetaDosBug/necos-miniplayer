import QtQuick
import QtTest
import Necos

// The lyrics view: the light reaches the end of every line on time and follows the letters
// (wrapped lines too), lines scroll as themselves (never a second copy, never a flash), seeks
// jump, pauses hold, and breaks and lyrics without timing have their own looks.
TestCase {
    id: tc
    name: "Lyrics"
    width: 420
    height: 260
    visible: true
    when: windowShown

    // What a player would get from NowPlaying: a song clock the test moves by hand.
    QtObject {
        id: fake
        property real pos: 0
        property bool playing: false
        readonly property real position: pos
        readonly property real length: 60000
        property bool lyricsAvailable: true
        property bool lyricsPlain: false
        readonly property bool useDemo: false
        readonly property real demoPos: 0
        readonly property int lyricsOffset: 0
        property var lyricTimeline: []
        readonly property var demoTimeline: lyricTimeline
        property bool tint: false
        signal positionJumped()
        property var clockFn: null
        function positionNow() { return clockFn ? clockFn() : pos; }
        function format(s) { return String(s); }
        function color(c) { return c; }
    }

    function entry(start, end, text, words) {
        return { start: start, end: end, sweepEnd: end, text: text, words: words || [], gap: false, estimated: !words };
    }
    // Lines of 3 s, 5.8 s, a long wrapped one, two identical ones and a break.
    readonly property var song: [
        entry(10000, 13000, "Rain on the window"),
        entry(13000, 18800, "A little cursor blinking"),
        entry(18800, 22000, "Coffee's gone cold but the screen is still warm tonight"),
        entry(22000, 24000, "Again"),
        entry(24000, 26000, "Again"),
        entry(26000, 28000, "Save the file"),
        { start: 29000, end: 36000, sweepEnd: 35600, text: "", words: [], gap: true, estimated: true },
        entry(36000, 39000, "After the break")
    ]

    Component {
        id: comp
        Rectangle {
            color: "black"
            width: 328
            height: 140
            property alias lyr: l
            property var props: ({})
            LyricsElement {
                id: l
                anchors.fill: parent
                live: true
                now: fake
                el: ({ type: "lyrics", props: Object.assign({ font: "", size: 20, weight: "700", color: "#80ffffff", otherColor: "#40ffffff",
                       otherScale: 0.7, align: "center", highlight: "sweep", karaokeColor: "#ffffffff", linesBefore: 1, linesAfter: 1,
                       fadeEdges: false, stagger: false }, parent.props) })
            }
        }
    }

    function make(props, timeline) {
        fake.playing = false;
        fake.lyricsPlain = false;
        fake.lyricsAvailable = true;
        fake.lyricTimeline = timeline || song;
        fake.pos = 0;
        const r = createTemporaryObject(comp, tc, { props: props || {} });
        waitForRendering(r);
        return r;
    }
    function lineFor(r, index) {
        const content = r.lyr.children[0].children[0];
        for (let i = 0; i < content.children.length; ++i) {
            const c = content.children[i];
            if (c.litPos !== undefined && c.index === index)
                return c;
        }
        return null;
    }
    function seek(ms) {
        fake.pos = ms;
        fake.positionJumped();
    }
    // Bright (lit) pixels of a delegate's area, and all of its text pixels.
    function pixels(r, line, band) {
        const img = grabImage(r);
        const p = line.mapToItem(r, 0, 0);
        const top = Math.max(0, Math.floor(p.y + (band ? band[0] : 0)));
        const bottom = Math.min(img.height, Math.ceil(p.y + (band ? band[1] : line.height * line.scale)));
        let lit = 0, any = 0;
        for (let y = top; y < bottom; ++y) {
            for (let x = 0; x < img.width; ++x) {
                const c = img.pixel(x, y);
                if (c.r > 0.2)
                    ++any;
                if (c.r > 0.85)
                    ++lit;
            }
        }
        return { lit: lit, any: any };
    }

    function test_sweepReachesTheEndOnTime_data() {
        return [{ tag: "3 s line", index: 0 }, { tag: "5.8 s line", index: 1 }];
    }
    function test_sweepReachesTheEndOnTime(data) {
        const e = song[data.index];
        // Jumping lines (no glide) so two runs look the same at the same moment.
        const lightAt = (highlight, ms) => {
            const r = make({ scroll: "instant", highlight: highlight });
            seek(e.end - 400);
            wait(80);
            fake.pos = ms;
            wait(80);
            const line = lineFor(r, data.index);
            const out = { pos: line.litPos / line.text.length, px: pixels(r, line).lit };
            r.destroy();
            wait(0);
            return out;
        };
        // A millisecond before the next line starts, the line is lit to its last letter…
        const almost = lightAt("sweep", e.end - 1);
        verify(almost.pos >= 0.99, "lit " + almost.pos);
        // …as much as a line lit all at once.
        const full = lightAt("line", e.end - 1);
        verify(full.px > 0);
        verify(almost.px / full.px > 0.97, "lit pixels " + almost.px + " of " + full.px);
        // Halfway through the time, halfway through the letters.
        const half = lightAt("sweep", e.start + (e.end - e.start) / 2);
        verify(Math.abs(half.pos - 0.5) <= 0.03, "half: " + half.pos);
    }

    function test_wordTimingLightsTheRightWord() {
        const words = [{ s: 10000, e: 10600, i: 0, n: 4 }, { s: 10600, e: 11500, i: 5, n: 2 }, { s: 11500, e: 13000, i: 8, n: 3 }];
        const r = make({ highlight: "auto" }, [entry(10000, 13000, "Rain on the window", words), entry(13000, 16000, "next")]);
        seek(11500 + 750); // the middle of "the"
        wait(80);
        const line = lineFor(r, 0);
        compare(line.litPos, 8 + 1.5);
        const x = line.edgeOn(line.litLine, line.litPos);
        verify(x > line.xs[8] && x < line.xs[11], "edge " + x + " inside 'the' " + line.xs[8] + ".." + line.xs[11]);
    }

    function test_wrappedLinesLightUpInOrder() {
        const r = make();
        seek(18800 + 600);
        wait(150);
        const line = lineFor(r, 2);
        verify(line.vlines.length >= 2, "the line wraps");
        verify(line.litLine === 0, "still on the first visual line");
        const v = line.vlines[1];
        const second = pixels(r, line, [v.y + 3, v.y + v.h - 3]);
        verify(second.any > 0);
        compare(second.lit, 0); // nothing lit on the second visual line yet
        const v0 = line.vlines[0];
        const first = pixels(r, line, [v0.y + 3, v0.y + v0.h - 3]);
        verify(first.lit > 0, "first visual line lit: " + JSON.stringify(first) + " litPos " + line.litPos + " " + JSON.stringify(line.vlines) + " y " + line.y + " op " + line.litOpacity);
    }

    function test_lineChangeScrollsTheSameLine() {
        const r = make({ scrollTime: 480 });
        seek(12000);
        wait(600);
        const old = lineFor(r, 0), next = lineFor(r, 1);
        const y0 = old.y;
        compare(old.scale, 1);
        fake.pos = 13000 - 150; // the scroll starts a moment before the line
        let lastY = old.y, lastLit = old.litOpacity, minOpacity = 1, frames = 0;
        const t0 = Date.now();
        while (Date.now() - t0 < 650) {
            wait(16);
            ++frames;
            verify(lineFor(r, 0) === old, "the same object the whole time");
            verify(old.y <= lastY + 0.01, "only moves up: " + lastY + " → " + old.y);
            verify(old.litOpacity <= lastLit + 1e-6 && lastLit - old.litOpacity < 0.5, "the light fades, never blinks");
            minOpacity = Math.min(minOpacity, next.opacity);
            lastY = old.y;
            lastLit = old.litOpacity;
        }
        verify(frames > 10);
        verify(old.y < y0 - 10, "moved up");
        compare(old.y, r.lyr.layoutY[0]);
        fuzzyCompare(old.scale, 0.7, 0.001);
        compare(next.scale, 1);
        verify(minOpacity >= 0.99, "the line coming in never dips: " + minOpacity);
        // Only one copy of each line in the view.
        const content = r.lyr.children[0].children[0];
        let copies = 0;
        for (let i = 0; i < content.children.length; ++i)
            if (content.children[i].text === song[1].text && content.children[i].visible)
                ++copies;
        compare(copies, 1);
    }

    function test_seeksJumpAtOnce() {
        const r = make();
        seek(10500);
        wait(500);
        seek(25000); // four lines later
        const line = lineFor(r, 4);
        compare(r.lyr.focusIndex, 4);
        compare(line.y, r.lyr.layoutY[4]); // already there, no glide through the song
        compare(line.scale, 1);
    }

    function test_pausedHoldsTheLight() {
        const r = make();
        seek(11000);
        wait(100);
        const line = lineFor(r, 0);
        const before = line.litPos;
        verify(before > 0);
        wait(500);
        compare(line.litPos, before);
    }

    function test_followsAPlayingClock() {
        const r = make();
        seek(11000);
        wait(100);
        const line = lineFor(r, 0);
        const before = line.litPos;
        const t0 = Date.now();
        fake.clockFn = () => 11000 + (Date.now() - t0); // no position signals: frames only
        fake.playing = true;
        wait(300);
        fake.playing = false;
        verify(line.litPos > before, "moved with the frames");
        fake.clockFn = null;
    }

    function test_repeatedLinesStillScroll() {
        const r = make();
        seek(23000);
        wait(600);
        const first = lineFor(r, 3), second = lineFor(r, 4);
        const y = first.y;
        fake.pos = 24100;
        wait(650);
        verify(first.y < y - 5, "the first 'Again' moved up");
        compare(second.scale, 1);
        compare(r.lyr.focusIndex, 4);
    }

    function test_breaksShowDots() {
        const r = make();
        seek(31000);
        wait(600);
        const gap = lineFor(r, 6);
        verify(gap.isGap);
        compare(r.lyr.focusIndex, 6);
        verify(gap.opacity > 0.99);
        verify(gap.gapFill > 0.2 && gap.gapFill < 0.5);
        // Shorter than asked for: no dots.
        const r2 = make({ gapMin: 8 });
        compare(r2.lyr.items.length, song.length - 1);
        // Or none at all.
        const r3 = make({ gapIndicator: "none" });
        compare(r3.lyr.items.length, song.length - 1);
    }

    function test_plainLyricsScrollWithTheSong() {
        const lines = [];
        for (let i = 0; i < 30; ++i)
            lines.push({ start: -1, end: -1, sweepEnd: -1, text: "Plain line " + i, words: [], gap: false, estimated: true });
        fake.lyricsAvailable = false;
        fake.lyricsPlain = true;
        fake.lyricTimeline = lines;
        fake.pos = 0;
        const r = createTemporaryObject(comp, tc, { props: {} });
        waitForRendering(r);
        fake.lyricsAvailable = false;
        verify(r.lyr.plain);
        wait(50);
        fake.pos = 30000; // halfway
        wait(50);
        const travel = r.lyr.contentHeight - r.lyr.height;
        verify(travel > 0);
        fuzzyCompare(r.lyr.plainOffset, travel / 2, 1);
        compare(lineFor(r, 0).litPos, 0); // no light without timing
        fake.lyricsPlain = false;
        fake.lyricsAvailable = true;
    }

    function test_oneLineModeKeepsTheTextTransitions() {
        const r = make({ linesBefore: 0, linesAfter: 0, transition: "slide" });
        seek(11000);
        wait(400);
        compare(r.lyr.currentLine, song[0].text);
        verify(r.lyr.oneLineLit > 0.3 && r.lyr.oneLineLit < 0.5);
        fake.pos = 13100;
        tryCompare(r.lyr, "currentLine", song[1].text);
    }
}
