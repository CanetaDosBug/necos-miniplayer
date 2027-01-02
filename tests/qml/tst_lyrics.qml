import QtQuick
import QtTest
import Necos
import "../../qml/engine/elements/LyricRows.js" as Rows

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
        property real rate: 1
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
    // The lines made so far (only those near the one being sung are).
    function lines(r) {
        const content = r.lyr.children[0].children[0], out = [];
        for (let i = 0; i < content.children.length; ++i) {
            const c = content.children[i].item;
            if (c && c.litPos !== undefined)
                out.push(c);
        }
        return out;
    }
    function lineFor(r, index) {
        return lines(r).find(c => c.index === index) || null;
    }
    // Waits (frames, not a fixed time) until a line is in place, its letters are measured and its
    // light has finished fading in or out: pixel checks then see the settled picture, however
    // busy the machine is.
    function settle(r, index) {
        tryVerify(() => {
            const l = lineFor(r, index);
            return l && l.y === r.lyr.layoutY[index] && Math.abs(l.scale - l.targetScale) < 1e-6
                && Math.abs(l.litOpacity - l.litTarget) < 1e-6 && (!l.lights || l.vlines.length > 0)
                && (!l.partial || l.cuttable);
        }, 10000, "line " + index + " settled");
        waitForRendering(r);
        return lineFor(r, index);
    }
    function seek(ms) {
        fake.pos = ms;
        fake.positionJumped();
    }
    // Pixel checks wait for the picture to settle (a layer can be a frame behind what it shows):
    // `check` returns "" once it holds, or what is still wrong.
    function eventually(check, timeout) {
        let why = check();
        const t0 = Date.now();
        while (why !== "" && Date.now() - t0 < (timeout || 10000)) {
            wait(20);
            why = check();
        }
        verify(why === "", why);
    }
    // The same pixels two grabs in a row: the settled picture, for checks that compare amounts.
    function steadyPixels(r, line, band) {
        let last = pixels(r, line, band);
        for (let i = 0; i < 50; ++i) {
            wait(20);
            const now = pixels(r, line, band);
            if (now.lit === last.lit && now.any === last.any)
                return now;
            last = now;
        }
        return last;
    }
    // Bright (lit) pixels of a delegate's area, and all of its text pixels.
    function pixels(r, line, band) {
        const img = grabImage(r);
        const p = line.mapToItem(r, 0, 0);
        const top = Math.max(0, Math.floor(p.y + (band ? band[0] : 0)));
        const bottom = Math.min(img.height, Math.ceil(p.y + (band ? band[1] : line.height * line.scale)));
        let lit = 0, any = 0;
        const columns = new Array(img.width).fill(0); // lit pixels, by x
        for (let y = top; y < bottom; ++y) {
            for (let x = 0; x < img.width; ++x) {
                const c = img.pixel(x, y);
                if (c.r > 0.2)
                    ++any;
                if (c.r > 0.85) {
                    ++lit;
                    ++columns[x];
                }
            }
        }
        return { lit: lit, any: any, columns: columns };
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
            settle(r, data.index);
            fake.pos = ms;
            const line = settle(r, data.index);
            const seen = steadyPixels(r, line);
            const out = { pos: line.litPos / line.text.length, px: seen.lit, columns: seen.columns };
            r.destroy();
            wait(0);
            return out;
        };
        // A millisecond before the next line starts, the line is lit to its last letter…
        const almost = lightAt("sweep", e.end - 1);
        verify(almost.pos >= 0.99, "lit " + almost.pos);
        // …like a line lit all at once: as a whole (the two are drawn in different ways, so the
        // letters' borders differ a little) and in its last letters.
        const full = lightAt("line", e.end - 1);
        verify(full.px > 0);
        let last = full.columns.length - 1;
        while (full.columns[last] === 0)
            --last;
        const ending = columns => columns.slice(last - 15, last + 1).reduce((sum, n) => sum + n, 0);
        const told = "lit pixels " + almost.px + " of " + full.px + ", in the last letters "
            + ending(almost.columns) + " of " + ending(full.columns);
        console.log(data.tag + ": " + told);
        verify(almost.px / full.px > 0.9, told);
        verify(ending(almost.columns) / ending(full.columns) > 0.85, told);
        // Halfway through the time, halfway through the letters.
        const half = lightAt("sweep", e.start + (e.end - e.start) / 2);
        verify(Math.abs(half.pos - 0.5) <= 0.03, "half: " + half.pos);
    }

    function test_wordTimingLightsTheRightWord() {
        const words = [{ s: 10000, e: 10600, i: 0, n: 4 }, { s: 10600, e: 11500, i: 5, n: 2 }, { s: 11500, e: 13000, i: 8, n: 3 }];
        const r = make({ highlight: "auto" }, [entry(10000, 13000, "Rain on the window", words), entry(13000, 16000, "next")]);
        seek(11500 + 750); // the middle of "the"
        const line = settle(r, 0);
        compare(line.litPos, 8 + 1.5);
        const x = line.edgeOn(line.litLine, line.litPos);
        verify(x > line.xs[8] && x < line.xs[11], "edge " + x + " inside 'the' " + line.xs[8] + ".." + line.xs[11]);
    }

    function test_wrappedLinesLightUpInOrder() {
        const r = make();
        seek(18800 + 600);
        const line = settle(r, 2);
        verify(line.vlines.length >= 2, "the line wraps");
        verify(line.litLine === 0, "still on the first visual line");
        const v = line.vlines[1], v0 = line.vlines[0];
        eventually(() => {
            const second = pixels(r, line, [v.y + 3, v.y + v.h - 3]);
            const first = pixels(r, line, [v0.y + 3, v0.y + v0.h - 3]);
            if (second.any === 0)
                return "the second visual line is drawn";
            if (second.lit !== 0) // nothing lit on the second visual line yet
                return "second visual line unlit: " + JSON.stringify(second);
            return first.lit > 0 ? "" : "first visual line lit: " + JSON.stringify(first) + " litPos " + line.litPos
                                         + " " + JSON.stringify(line.vlines) + " y " + line.y + " op " + line.litOpacity;
        });
    }

    function test_lineChangeScrollsTheSameLine() {
        const r = make({ scrollTime: 480 });
        seek(12000);
        settle(r, 0);
        const old = lineFor(r, 0), next = lineFor(r, 1);
        const y0 = old.y;
        compare(old.scale, 1);
        fake.pos = 13000 - 150; // the scroll starts a moment before the line
        let lastY = old.y, lastLit = old.litOpacity, minOpacity = 1, frames = 0;
        const t0 = Date.now();
        for (let last = t0; Date.now() - t0 < 650 || frames <= 10; ++frames) {
            wait(16);
            const took = Date.now() - last;
            last += took;
            verify(lineFor(r, 0) === old, "the same object the whole time");
            verify(old.y <= lastY + 0.01, "only moves up: " + lastY + " → " + old.y);
            verify(old.litOpacity <= lastLit + 1e-6 && (lastLit - old.litOpacity < 0.5 || took > 60), "the light fades, never blinks");
            minOpacity = Math.min(minOpacity, next.opacity);
            lastY = old.y;
            lastLit = old.litOpacity;
        }
        verify(old.y < y0 - 10, "moved up");
        tryCompare(old, "y", r.lyr.layoutY[0]);
        tryVerify(() => Math.abs(old.scale - 0.7) < 0.001, 10000, "the old line shrank");
        tryCompare(next, "scale", 1);
        verify(minOpacity >= 0.99, "the line coming in never dips: " + minOpacity);
        // Only one copy of each line in the view.
        compare(lines(r).filter(c => c.text === song[1].text && c.visible).length, 1);
    }

    // A long song: only the lines near the one being sung are made (a song change stays quick),
    // and a line coming into view was made before it shows: it glides in, as the same object.
    function test_longSongsMakeOnlyTheLinesNearby() {
        const many = [];
        for (let i = 0; i < 300; ++i)
            many.push(entry(1000 + i * 2000, 3000 + i * 2000, "Line number " + i));
        const r = make({}, many);
        seek(100500);
        tryCompare(r.lyr, "focusIndex", 49);
        tryVerify(() => lines(r).length === 7, 10000, "the line being sung, one each way in view, two more each way: " + lines(r).length);
        const coming = lineFor(r, 51);
        verify(coming, "two lines ahead: made already");
        verify(!coming.inWindow && !coming.visible, "but not in view yet");
        fake.pos = 101000 - 150;
        tryCompare(r.lyr, "focusIndex", 50);
        verify(lineFor(r, 51) === coming, "the same object as it comes into view");
        tryVerify(() => coming.opacity > 0.99, 10000, "it fades in");
        verify(!lineFor(r, 46), "lines left far behind are let go");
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
        const line = settle(r, 0);
        const before = line.litPos;
        verify(before > 0);
        wait(500);
        compare(line.litPos, before);
    }

    function test_followsAPlayingClock() {
        const r = make();
        seek(11000);
        const line = settle(r, 0);
        const before = line.litPos;
        const t0 = Date.now();
        fake.clockFn = () => 11000 + (Date.now() - t0); // no position signals: frames only
        fake.playing = true;
        tryVerify(() => line.litPos > before, 10000, "moved with the frames");
        fake.playing = false;
        fake.clockFn = null;
    }

    // Nothing that follows the song continuously (one line at a time, no light): no work on every
    // frame, and still every line comes in on time, at the song's speed too.
    function test_idleBetweenLinesYetOnTime_data() {
        return [{ tag: "normal speed", rate: 1 }, { tag: "double speed", rate: 2 }];
    }
    function test_idleBetweenLinesYetOnTime(data) {
        const r = make({ linesBefore: 0, linesAfter: 0, highlight: "none", transition: "none" });
        let late = 1000, changedAt = 0;
        r.lyr.focusIndexChanged.connect(() => { if (!changedAt) changedAt = Date.now(); });
        for (let i = 0; i < 5 && late >= 60; ++i) { // (once more, if the computer stalled right then)
            seek(11000);
            tryCompare(r.lyr, "currentLine", song[0].text);
            changedAt = 0;
            // The next line is due at 13000 - 200 (it comes in a moment early): 200 ms of song away.
            fake.rate = data.rate;
            const t0 = Date.now();
            fake.clockFn = () => 12600 + data.rate * (Date.now() - t0);
            fake.playing = true;
            verify(!r.lyr.everyFrame, "nothing to follow on every frame");
            tryVerify(() => changedAt > 0, 10000, "the next line came in");
            late = changedAt - (t0 + 200 / data.rate);
            verify(late >= -1, "never early: " + late);
            compare(r.lyr.currentLine, song[1].text);
            verify(!r.lyr.everyFrame);
            fake.playing = false;
            fake.clockFn = null;
            fake.rate = 1;
        }
        verify(late < 60, "on time: " + late + " ms late");
    }

    // A light sweeping through the line is followed on every frame; once it has reached the end,
    // nothing is until the next line.
    function test_everyFrameOnlyWhileTheLightMoves() {
        const r = make({ highlight: "sweep" });
        seek(12000);
        settle(r, 0);
        const t0 = Date.now();
        fake.clockFn = () => 12000 + (Date.now() - t0);
        fake.playing = true;
        verify(r.lyr.everyFrame, "sweeping");
        // Past the light of the last line, before the break's dots: still.
        fake.clockFn = () => 28400;
        seek(28400);
        tryVerify(() => !r.lyr.everyFrame, 10000, "nothing moves");
        // "Line" lights the whole line at once: nothing to follow in between either.
        const l = make({ highlight: "line" });
        seek(12000);
        fake.playing = true;
        verify(!l.lyr.everyFrame);
        fake.playing = false;
        fake.clockFn = null;
    }

    // A line with tags in it is drawn as it is written.
    function test_linesAreNeverMarkup() {
        const ink = (text) => {
            const r = make({ highlight: "none", linesBefore: 0, linesAfter: 1, color: "#ffffffff" }, [entry(1000, 5000, text), entry(5000, 9000, "")]);
            seek(1500);
            let seen = 0;
            eventually(() => { seen = steadyPixels(r, settle(r, 0)).any; return seen ? "" : "nothing drawn"; });
            return seen;
        };
        verify(ink("<b>x</b>") > 3 * ink("x"));
    }

    function test_repeatedLinesStillScroll() {
        const r = make();
        seek(23000);
        settle(r, 3);
        const first = lineFor(r, 3), second = lineFor(r, 4);
        const y = first.y;
        fake.pos = 24100;
        tryCompare(r.lyr, "focusIndex", 4);
        settle(r, 4);
        verify(first.y < y - 5, "the first 'Again' moved up");
        compare(second.scale, 1);
    }

    function test_breaksShowDots() {
        const r = make();
        seek(31000);
        const gap = settle(r, 6);
        verify(gap.isGap);
        compare(r.lyr.focusIndex, 6);
        tryVerify(() => gap.opacity > 0.99, 10000, "the break fades in");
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
        verify(r.lyr.children[0].clip, "without the edge fade, the box cuts the long list");
        tryVerify(() => r.lyr.contentHeight > r.lyr.height, 10000, "the plain lines are laid out");
        fake.pos = 30000; // halfway
        tryVerify(() => Math.abs(r.lyr.plainOffset - (r.lyr.contentHeight - r.lyr.height) / 2) <= 1, 10000, "halfway through the lines too");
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

    // Count the pixels of one color family in a box of the grab.
    function count(img, x0, y0, x1, y1, test) {
        let n = 0;
        for (let y = Math.max(0, Math.floor(y0)); y < Math.min(img.height, Math.ceil(y1)); ++y)
            for (let x = Math.max(0, Math.floor(x0)); x < Math.min(img.width, Math.ceil(x1)); ++x)
                if (test(img.pixel(x, y)))
                    ++n;
        return n;
    }
    function magenta(c) { return c.r > 0.8 && c.g < 0.62 && c.b > 0.8; }

    // A highlighter: a band of the sung color behind the words sung so far, under the text, and it
    // stays on the lines already sung (like on paper).
    function test_markerSitsBehindTheSungWords() {
        const r = make({ highlight: "sweep", highlightStyle: "marker", karaokeColor: "#ffff00ff", scroll: "instant" });
        seek(10000 + 1500); // halfway through "Rain on the window"
        const line = settle(r, 0);
        verify(line.partial);
        const v = line.vlines[0], p = line.mapToItem(r, 0, 0);
        const mid = p.x + line.edgeOn(0, line.litPos);
        eventually(() => {
            const img = grabImage(r);
            const sung = count(img, p.x + v.x0, p.y, mid - 4, p.y + line.height, magenta);
            const toCome = count(img, mid + line.feather + 4, p.y, p.x + v.x1 + 6, p.y + line.height, magenta);
            // The words stay readable on it: the text is drawn over the mark, not under it.
            const ink = count(img, p.x + v.x0, p.y, mid - 4, p.y + line.height, (c) => c.r > 0.9 && c.g > 0.45 && c.g < 0.62 && c.b > 0.9);
            return sung <= 40 ? "a mark behind the sung words: " + sung
                 : toCome !== 0 ? "no mark on the words to come: " + toCome
                 : ink <= 10 ? "text over the mark: " + ink : "";
        });
        // Once the line has moved up, it keeps its mark.
        seek(13500);
        const past = settle(r, 0);
        verify(past.d < 0);
        compare(past.litOpacity, 1);
        const q = past.mapToItem(r, 0, 0);
        eventually(() => {
            const n = count(grabImage(r), q.x, q.y, q.x + past.width * past.scale, q.y + past.height * past.scale, magenta);
            return n > 40 ? "" : "still marked: " + n;
        });
    }

    // Arabic and Hebrew are read from the right, and the light comes from there, in every view.
    function test_lightComesFromWhereTheLineIsRead_data() {
        const rows = [];
        for (const [name, props] of [["scrolling", {}], ["scrolling, wrapped", { overflow: "wrap", size: 24 }], ["one line", { linesBefore: 0, linesAfter: 0 }],
                                     ["one line, wrapped", { linesBefore: 0, linesAfter: 0, overflow: "wrap", size: 24 }]])
            for (const style of ["glow", "marker"])
                for (const align of ["left", "center", "right"])
                    for (const text of ["أكتب رسالة في الصباح", "Writing a letter today"])
                        rows.push({ tag: [name, style, align, text[0] === "W" ? "Latin" : "Arabic"].join(", "), text: text, wraps: !!props.overflow,
                                    props: Object.assign({ highlightStyle: style, align: align, karaokeColor: "#ffff00ff", color: "#ff00a000", scroll: "instant", transition: "none" }, props) });
        return rows;
    }
    function test_lightComesFromWhereTheLineIsRead(data) {
        const fromRight = data.text[0] !== "W";
        const words = data.wraps ? data.text + " " + data.text : data.text; // (two rows: the first lights up first)
        const r = make(data.props, [entry(10000, 14000, words)]);
        for (const [at, done] of [[0.25, 0.25], [1.2, 1]]) {
            seek(10000 + 4000 * at);
            eventually(() => {
                const img = grabImage(r), line = lineFor(r, 0);
                const row = data.wraps ? (line ? line.vlines[0] : r.lyr.oneRows[0]) : null;
                const y0 = !row ? 0 : line ? line.mapToItem(r, 0, row.y).y : r.lyr.oneTop + row.y, y1 = row ? y0 + row.h : img.height;
                let left = img.width, right = 0, lit = [];
                for (let x = 0; x < img.width; ++x) {
                    const ink = count(img, x, y0, x + 1, y1, (c) => c.r > 0.35 || c.g > 0.35), light = count(img, x, y0, x + 1, y1, (c) => c.r > 0.35 && c.b > 0.35);
                    if (ink) { left = Math.min(left, x); right = x; }
                    if (light) lit.push(x);
                }
                if (left >= right)
                    return "nothing drawn";
                if (!lit.length)
                    return "nothing lit";
                const a = (lit[0] - left) / (right - left), b = (lit[lit.length - 1] - left) / (right - left), share = data.wraps ? Math.min(1, done * 2) : done;
                const near = (v, want) => Math.abs(v - want) < 0.16;
                return (fromRight ? near(b, 1) && near(a, 1 - share) : near(a, 0) && near(b, share)) ? "" : "lit from " + a.toFixed(2) + " to " + b.toFixed(2) + " at " + at;
            });
        }
    }

    // Lines with words of both directions: wherever they wrap, the light knows which way each row is
    // read and covers all of its letters.
    Component {
        id: mixedLine
        Rectangle {
            property alias edit: e
            color: "white"
            width: 380
            height: 220
            TextEdit { id: e; x: 30; font.family: "Adwaita Sans"; font.pixelSize: 24; readOnly: true; textFormat: TextEdit.PlainText }
        }
    }
    function test_rowsOfMixedLines_data() {
        return [
            { tag: "Arabic in an English line", text: "I have been calling you حبيبي all night long حبيبي and you" },
            { tag: "English in an Arabic line", text: "أكتب رسالة إلى baby في الصباح tonight إلى اليوم" },
            { tag: "Hebrew", text: "אני אוהב אותך baby כל הלילה my love ועד הבוקר" },
            { tag: "the last word turns", text: "I love you حبيبي", whole: true },
            { tag: "the last word turns, Arabic", text: "أحبك يا baby", whole: true }
        ];
    }
    function test_rowsOfMixedLines(data) {
        const page = createTemporaryObject(mixedLine, tc), e = page.edit, arabic = /[\u0590-\u08ff]/;
        e.text = data.text;
        for (const w of data.whole ? [320] : [132, 156, 204, 264, 312]) {
            e.width = w;
            e.wrapMode = TextEdit.Wrap;
            waitForRendering(page, 200);
            const rows = Rows.measure(e, 12).rows, img = grabImage(page);
            rows.forEach((r, k) => {
                const words = data.text.slice(r.c0, r.c1), where = data.tag + ", " + w + " px, row " + k + " [" + words + "]";
                let left = img.width, right = 0;
                for (let x = 0; x < img.width; ++x)
                    if (count(img, x, r.y + 1, x + 1, Math.min(img.height, r.y + r.h - 1), (c) => c.r < 0.5)) { left = Math.min(left, x - e.x); right = x - e.x; }
                compare(r.rtl, arabic.test(words) && (arabic.test(data.text[0]) || !/[a-z]/i.test(words)), where);
                verify(r.x0 <= left + 4 && r.x1 >= right - 4, where + ": letters from " + left + " to " + right + ", light from " + r.x0 + " to " + r.x1);
            });
        }
    }
    function test_whatALineIsReadFrom() {
        for (const t of ["أكتب", "♪ أكتب ♪", "“أكتب”", "…אני", "— אני", "❤ أكتب", "🎵 أكتب", "\u200fHey", "12 أكتب", "١٢ أكتب"])
            verify(Rows.fromRight(t), t);
        for (const t of ["Hey", "♪ Hey أكتب", "“Élan”", "夜に駆ける", "♪ 사랑", "日本 أكتب", "12", "♪", "", "١٢ Hey", "\u200eأكتب"])
            verify(!Rows.fromRight(t), t);
    }
    // A box so narrow that a row holds one letter: nothing in the row but that letter tells its direction.
    function test_rowsOfOneLetter() {
        const page = createTemporaryObject(mixedLine, tc), e = page.edit;
        e.wrapMode = TextEdit.Wrap;
        e.width = 30;
        for (const text of ["מ מ מ מ", "W W W W"]) {
            e.text = text;
            waitForRendering(page, 200);
            const rows = Rows.measure(e, 18).rows, img = grabImage(page);
            compare(rows.length, 4, text);
            rows.forEach((r, k) => {
                let left = img.width, right = 0;
                for (let x = 0; x < img.width; ++x)
                    if (count(img, x, r.y + 1, x + 1, Math.min(img.height, r.y + r.h - 1), (c) => c.r < 0.5)) { left = Math.min(left, x - e.x); right = x - e.x; }
                compare(r.rtl, text[0] === "מ", text + ", row " + k);
                verify(r.x0 <= left + 4 && r.x1 >= right - 4, text + ", row " + k + ": letter from " + left + " to " + right + ", light from " + r.x0 + " to " + r.x1);
            });
        }
    }

    // Only the line being sung, in a box that has room for more rows: a long line goes on over the
    // next row, and the light goes along the rows in order.
    function test_oneLineWrapsAndLightsRowByRow() {
        const r = make({ linesBefore: 0, linesAfter: 0, overflow: "wrap", transition: "none", highlight: "sweep", size: 20 });
        seek(18800 + 700);
        tryVerify(() => r.lyr.currentLine === song[2].text && r.lyr.oneRows.length >= 2, 10000, "the long line wraps");
        tryVerify(() => r.lyr.oneLineLit > 0.05 && r.lyr.oneLineLit < 0.3, 10000, "lit a little: " + r.lyr.oneLineLit);
        waitForRendering(r);
        const rows = r.lyr.oneRows, top = r.lyr.oneTop;
        const bright = (c) => c.r > 0.85;
        const textPx = (c) => c.r > 0.2;
        eventually(() => {
            const img = grabImage(r);
            const row0 = count(img, 0, top + rows[0].y + 2, img.width, top + rows[0].y + rows[0].h - 2, bright);
            const row1 = count(img, 0, top + rows[1].y + 2, img.width, top + rows[1].y + rows[1].h - 2, bright);
            const row1Text = count(img, 0, top + rows[1].y + 2, img.width, top + rows[1].y + rows[1].h - 2, textPx);
            return row0 <= 0 ? "the first row lights up first: " + row0
                 : row1Text <= 0 ? "the second row is drawn"
                 : row1 !== 0 ? "the second row not lit yet: " + row1 : "";
        });
        // Both rows fit in the box (nothing spills over its edges).
        verify(top >= 0 && top + rows[rows.length - 1].y + rows[rows.length - 1].h <= r.lyr.height + 1);
    }
}
