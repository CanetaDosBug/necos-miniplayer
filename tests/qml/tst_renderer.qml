import QtQuick
import QtTest
import Necos
import "qrc:/qt/qml/Necos/Schema.js" as Schema

// Every built-in template must load and draw something, with sample data.
TestCase {
    id: tc
    name: "Renderer"
    width: 900
    height: 700
    visible: true // hidden items don't animate (by design), so the test stage must be visible
    when: windowShown

    Component {
        id: rendererComp
        SkinRenderer { demo: true }
    }

    function test_allBuiltinSkinsRender_data() {
        // (and some of 1.4: players made from them, or shared by others, still draw)
        return Skins.listSkins().filter(s => s.builtin).map(s => ({ tag: s.id, id: s.id }))
            .concat(["fluffy-cloud", "webcore", "frosted-glass", "matcha"].map(n => ({ tag: "1.4: " + n, id: n, old: true })));
    }
    function test_allBuiltinSkinsRender(data) {
        const skin = JSON.parse(data.old ? TestFiles.oldPlayer(data.id) : Skins.loadSkin(data.id));
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        verify(r, "renderer created");
        compare(r.width, skin.canvas.width);
        compare(r.height, skin.canvas.height);
        tryVerify(() => colorsIn(r) > 3, 10000, data.id + " drew something");
    }

    function test_editModeAndRev() {
        const skin = JSON.parse(Skins.loadSkin("builtin:dusk"));
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, editMode: true });
        const before = skin.elements[0].w;
        skin.elements[0] = Object.assign({}, skin.elements[0], { w: before / 2 });
        r.rev++;
        wait(50);
        verify(r.now.title.length > 0);
        compare(r.now.format("{title} · {position}/{duration}").indexOf("{"), -1);
    }

    // An image element without an image says where it is in the editor, and nothing on the player.
    function test_imageWithoutAnImage() {
        const skin = { canvas: { width: 80, height: 80 }, assets: {}, elements: [Object.assign(Schema.create("sticker", { width: 80, height: 80 }), { x: 0, y: 0, w: 80, h: 80 })] };
        const inEditor = createTemporaryObject(rendererComp, tc, { skin: skin, editMode: true });
        const onPlayer = createTemporaryObject(rendererComp, tc, { skin: skin, x: 100 });
        waitForRendering(onPlayer);
        verify(colorsIn(inEditor) > 1);
        compare(colorsIn(onPlayer), 1); // the window behind it
    }
    // How many colors a picture of it has, looking at every 7th pixel (pictures have the window behind them: no alpha).
    function colorsIn(item) {
        const img = grabImage(item), colors = new Set();
        for (let y = 2; y < img.height; y += 7)
            for (let x = 2; x < img.width; x += 7)
                colors.add(String(img.pixel(x, y)));
        return colors.size;
    }

    // The Lyrics Card shows sample lines with the sample songs, and they follow the position.
    function test_lyricsFollowTheSampleSong() {
        const r = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(Skins.loadSkin("builtin:lyric-sheet")), forceDemo: true });
        const n = r.now;
        verify(n.lyricsAvailable);
        n.demoPos = 1000;
        compare(n.lyricCurrent, ""); // the intro
        verify(!n.lyricStarted);
        n.demoPos = 2600 + n.demoLyricMs * 1.5;
        compare(n.lyricCurrent, n.demoLines[1]);
        compare(n.lyricPrevious, n.demoLines[0]);
        compare(n.lyricNext, n.demoLines[2]);
        compare(n.lyricStart, 2600 + n.demoLyricMs);
        compare(n.lyricEnd, 2600 + n.demoLyricMs * 2);
        // The element: the line being sung, with the ones around it.
        let lyr = null;
        for (let i = 0; i < r.skin.elements.length; ++i)
            if (r.skin.elements[i].type === "lyrics")
                lyr = r.hostAt(i).content;
        verify(lyr, "the lyrics element");
        tryCompare(lyr, "currentLine", n.demoLines[1]);
        compare(lyr.items[lyr.focusIndex - 1].text, n.demoLines[0]);
        compare(lyr.items[lyr.focusIndex + 1].text, n.demoLines[2]);
        compare(lyr.hint, ""); // the player itself never explains
        verify(!lyr.offHint);
    }

    // With lyrics turned off, the player says (in one faint line) how to get them; gallery cards
    // and pictures sing their sample lines instead.
    // With no music on, players show real songs, each with its cover and the colors of that cover.
    function test_sampleSongs() {
        const skin = skinWith({ type: "cover", x: 0, y: 0, w: 60, h: 60, props: {} });
        const seen = {};
        for (let i = 0; i < 8; ++i) {
            const r = createTemporaryObject(rendererComp, tc, { skin: Object.assign({}, skin, { meta: { name: "t", sample: i } }), forceDemo: true, active: false });
            const n = r.now;
            verify(n.title && n.artist && n.album && n.length > 60000, "song " + i);
            verify(!seen[n.title] && !seen[n.artUrl]);
            seen[n.title] = seen[n.artUrl] = true;
            verify(n.position > 0 && n.position < n.length);
            verify(Media.colorsOf(n.artUrl).main !== Media.colorsOf("").main, "it has colors of its own: " + n.artUrl);
            compare(n.main, Media.colorsOf(n.artUrl).main);
            const find = (x) => x.source !== undefined && String(x.source) === n.artUrl && x.status !== undefined ? x : x.children.map(find).find(c => !!c);
            tryVerify(() => { const img = find(r.hostAt(0).content); return !!img && img.status === Image.Ready; }, 10000, "its cover loads");
        }
        // Next and previous go around the list, starting from the player's own.
        const r = createTemporaryObject(rendererComp, tc, { skin: Object.assign({}, skin, { meta: { sample: 7 } }), forceDemo: true });
        const last = r.now.title;
        r.now.act("next");
        compare(r.now.title, "Gymnopédie No. 1");
        compare(r.now.position, 0);
        r.now.act("previous");
        compare(r.now.title, last);
        // Another player in the same place (the editor): its own song.
        r.skin = Object.assign({}, skin, { meta: { sample: 2 } });
        compare(r.now.title, "Maple Leaf Rag");
    }

    function test_lyricsOffLeavesAHint() {
        compare(Lyrics.status, "off");
        const skin = JSON.parse(Skins.loadSkin("builtin:lyric-sheet"));
        const lyricsOf = r => {
            for (let i = 0; i < r.skin.elements.length; ++i)
                if (r.skin.elements[i].type === "lyrics")
                    return r.hostAt(i).content;
            return null;
        };
        const player = createTemporaryObject(rendererComp, tc, { skin: skin, demo: false });
        const lyr = lyricsOf(player);
        verify(lyr.offHint);
        compare(lyr.currentLine, "");
        const card = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(JSON.stringify(skin)), preview: true });
        verify(!lyricsOf(card).offHint);
        verify(lyricsOf(card).currentLine.length > 0);
    }

    // "For a moment when the song changes": there with the first song, gone after a while, back
    // with the next song and while the mouse is over the player.
    function test_songChangeShowsForAMoment() {
        const skin = { canvas: { width: 200, height: 60 }, elements: [
            { type: "text", name: "Title card", x: 10, y: 10, w: 180, h: 30, props: { text: "{title}" }, show: "songchange" }] };
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, forceDemo: true });
        const host = r.hostAt(0);
        verify(host.shownNow, "shown with the first song");
        host.songMomentMs = 150;
        tryVerify(() => !host.shownNow, 10000, "gone after a while");
        tryVerify(() => !host.visible, 10000, "faded out");
        r.now.act("next");
        verify(host.shownNow, "back with the next song");
        tryVerify(() => !host.shownNow, 10000);
        r.hovered = true;
        verify(host.shownNow, "the mouse brings it back");
        r.hovered = false;
        verify(!host.shownNow);
        // Set to something else and back (the editor): there again for its moment, then gone.
        const el = host.el;
        host.el = Object.assign({}, el, { show: "always" });
        verify(host.shownNow);
        host.el = Object.assign({}, el, { show: "songchange" });
        verify(host.shownNow, "picked again: shown for a moment");
        tryVerify(() => !host.shownNow, 10000, "and gone again");
        // In the editor it is there as long as it is the layer being edited.
        const ed = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(JSON.stringify(skin)), editMode: true, picked: 0 });
        ed.hostAt(0).songMomentMs = 1;
        tryVerify(() => !ed.hostAt(0).songMoment, 10000, "its moment is over");
        verify(ed.hostAt(0).shownNow);
        ed.picked = -1;
        verify(!ed.hostAt(0).shownNow);
    }

    // "Tint with album colors": colorful colors turn toward the album's hue; grays and players
    // without the setting don't change.
    function test_albumTintTurnsColors() {
        const skin = JSON.parse(TestFiles.oldPlayer("matcha"));
        const plain = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(JSON.stringify(skin)), forceDemo: true });
        verify(!plain.now.tint);
        compare(plain.now.color("#ff7ee0a8"), "#ff7ee0a8");
        skin.window = Object.assign({}, skin.window || {}, { albumTint: true });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, forceDemo: true });
        const n = r.now;
        verify(n.tint);
        verify(n.tintKeyHue >= 0);
        const green = Qt.color("#ff7ee0a8");
        const out = Qt.color(n.color("#ff7ee0a8"));
        const hueGap = (a, b) => { const d = Math.abs(a - b) % 1; return Math.min(d, 1 - d); };
        verify(hueGap(out.hslHue, green.hslHue) > 0.1, "the hue moved");
        verify(Math.abs(out.hslLightness - green.hslLightness) < 0.02, "lightness kept");
        verify(Math.abs(out.hslSaturation - green.hslSaturation) < 0.03, "saturation kept");
        compare(Qt.color(n.color("#ff808080")).toString(), Qt.color("#ff808080").toString()); // gray stays gray
        compare(Qt.color(n.color("#40ff0000")).a.toFixed(2), Qt.color("#40ff0000").a.toFixed(2)); // transparency kept
        // The main color itself sits on the album's hue.
        const keyColor = Qt.hsla(n.tintKeyHue, 0.6, 0.5, 1);
        verify(hueGap(Qt.color(n.tinted(keyColor.toString())).hslHue, n.main.hslHue) < 0.02);
    }

    // Every color field of every element (gradient stops, borders, tracks, outlines…) turns with
    // the album, not just the main fill: each one is read through the tint.
    function test_albumTintReachesEveryColorField_data() {
        return Schema.order.filter(t => t !== "html").map(t => ({ tag: t, type: t }));
    }
    function test_albumTintReachesEveryColorField(data) {
        const green = "#ff20c040";
        const props = { fillType: "linear", strokeType: "gradient" };
        const keys = Schema.types[data.type].fields.filter(f => f.t === "color").map(f => f.k);
        verify(keys.length > 0);
        for (const k of keys)
            props[k] = green;
        const skin = Object.assign(skinWith({ type: data.type, x: 10, y: 10, w: 120, h: 60, props: props }), { window: { albumTint: true } });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, forceDemo: true });
        verify(r.now.tint);
        const el = r.hostAt(0).content;
        verify(el, "element made");
        const hueGap = (a, b) => { const d = Math.abs(a - b) % 1; return Math.min(d, 1 - d); };
        for (const k of keys)
            verify(hueGap(Qt.color(el.v(k)).hslHue, Qt.color(green).hslHue) > 0.1, data.type + "." + k + " is tinted: " + el.v(k));
        // …and the element really reads them that way (a raw() color would skip the tint). The
        // lyrics hand theirs to text lines, which tint them in turn.
        if (data.type === "lyrics")
            return;
        const name = data.type.charAt(0).toUpperCase() + data.type.slice(1) + "Element.qml";
        const src = TestFiles.read(":/qt/qml/Necos/" + name);
        verify(src.length > 0, name);
        for (const k of keys)
            verify(src.indexOf("v(\"" + k + "\")") >= 0, name + " reads " + k + " through v()");
    }

    function test_nowPlayingTokens() {
        const r = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(Skins.loadSkin("builtin:card")) });
        const n = r.now;
        verify(n.useDemo || n.live);
        compare(n.time(0), "0:00");
        compare(n.time(61000), "1:01");
        compare(n.time(3723000), "1:02:03");
        verify(/\d:\d\d/.test(n.format("{time}")));
        verify(n.format("{date}").length >= 4);
        compare(n.format("{nothing}"), "{nothing}");
        // Words that go with a token leave with it.
        compare(n.format("{artist?by }{artist}!"), "by " + n.artist + "!");
        n.demoSays = { artist: "" };
        compare(n.format("{artist?by }{artist}!"), "!");
        n.demoSays = { title: "{artist?by }" }; // (a title is never read as one)
        compare(n.format("{title}"), "{artist?by }");
        n.demoSays = ({});
        // With no music app around there is still a name for it.
        compare(createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 0, y: 0, w: 50, h: 20, props: {} }), demo: false }).now.format("{player}"), "Music");
        compare(createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 0, y: 0, w: 50, h: 20, props: {} }), demo: false }).now.format("{player?on }{player}"), "Music");
        const c = n.color("auto:main/50");
        verify(Math.abs(c.a - 0.5) < 0.02);
        compare(n.color("#ff0000"), "#ff0000");
    }

    function test_blurHostsFound() {
        const r = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(TestFiles.oldPlayer("frosted-glass")) });
        tryVerify(() => r.blurHosts().length === 1, 10000);
        const r2 = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(Skins.loadSkin("builtin:card")) });
        compare(r2.blurHosts().length, 0);
    }

    function skinWith(el) {
        return { format: "necos-miniplayer-skin", version: 1, meta: { name: "t" }, canvas: { width: 200, height: 80 }, assets: {}, elements: [el] };
    }

    // Your own SVG path draws every circle in it, like an SVG viewer: two circles side by side, a
    // dot drawn over a disc (it stays filled, SVG's nonzero rule) and, when asked, the same dot
    // cutting a hole (even-odd). Without a viewBox, arcs measure as far as they really reach.
    function test_customPathDrawsEveryArcCircle_data() {
        const circle = (cx, cy, r) => "M" + (cx - r) + " " + cy + " A" + r + " " + r + " 0 1 0 " + (cx + r) + " " + cy
                                      + " A" + r + " " + r + " 0 1 0 " + (cx - r) + " " + cy + " Z";
        const twoCircles = circle(25, 50, 20) + " " + circle(75, 50, 20);
        const dotOnDisc = circle(50, 50, 45) + " " + circle(50, 50, 15);
        return [
            { tag: "side by side", path: twoCircles, viewBox: "0 0 100 100", rule: "", inside: [[25, 50], [75, 50], [10, 50], [90, 50]], outside: [[50, 50], [25, 20]] },
            { tag: "relative arcs", path: "M5 50 a20 20 0 1 0 40 0 a20 20 0 1 0 -40 0 z M55 50 a20 20 0 1 0 40 0 a20 20 0 1 0 -40 0 z",
              viewBox: "0 0 100 100", rule: "", inside: [[25, 50], [75, 50]], outside: [[50, 50]] },
            { tag: "dot on a disc", path: dotOnDisc, viewBox: "0 0 100 100", rule: "", inside: [[50, 50], [50, 20], [15, 50]], outside: [[3, 3]] },
            { tag: "dot cuts a hole", path: dotOnDisc, viewBox: "0 0 100 100", rule: "evenodd", inside: [[50, 20], [15, 50]], outside: [[50, 50]] },
            // no viewBox: the two circles fill the box (90 × 40 drawing in 100 × 100), so the
            // leftmost circle reaches the left edge and stays round enough to cover its middle
            { tag: "no viewBox", path: twoCircles, viewBox: "", rule: "", inside: [[4, 50], [22, 50], [78, 50], [96, 50], [22, 10], [22, 90]], outside: [[50, 50]] },
            // a player made before format 3 keeps its old measure (arcs as end point ± radius:
            // a 130 × 40 drawing), so its circles sit further in, as they always did
            { tag: "made before format 3", path: twoCircles, viewBox: "", rule: "evenodd", legacy: true,
              inside: [[31, 50], [69, 50]], outside: [[4, 50], [96, 50], [50, 50]] }
        ];
    }
    function test_customPathDrawsEveryArcCircle(data) {
        const props = { shape: "custom", path: data.path, viewBox: data.viewBox, fillType: "solid", fill: "#ffff0000", strokeType: "none" };
        if (data.rule)
            props.fillRule = data.rule;
        if (data.legacy)
            props.legacyBounds = true;
        const skin = skinWith({ type: "frame", x: 0, y: 0, w: 100, h: 100, props: props });
        skin.canvas = { width: 100, height: 100 };
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        wait(100);
        const img = grabImage(r);
        const k = img.width / r.width;
        // (the stage behind the player is white: red is the shape, white is nothing drawn)
        for (const [x, y] of data.inside) {
            const c = img.pixel(Math.floor(x * k), Math.floor(y * k));
            verify(c.r > 0.9 && c.g < 0.15, data.tag + ": filled at " + x + "," + y + " (" + c + ")");
        }
        for (const [x, y] of data.outside) {
            const c = img.pixel(Math.floor(x * k), Math.floor(y * k));
            verify(c.g > 0.85, data.tag + ": empty at " + x + "," + y + " (" + c + ")");
        }
    }

    function test_coverReload() {
        const skin = skinWith({ type: "cover", x: 0, y: 0, w: 60, h: 60, props: { transition: "fade", transitionTime: 2000 } });
        const r = createTemporaryObject(rendererComp, tc, { skin, forceDemo: true, reduceMotion: true });
        const cover = r.hostAt(0).content;
        const find = x => x.ready !== undefined && x.shown !== undefined ? x : x.children.map(find).find(c => !!c);
        const img = find(cover);
        tryVerify(() => img.ready);
        verify(!cover.swapping);
        r.reduceMotion = false;
        r.pixelScale = 2;
        tryCompare(img, "status", Image.Ready);
        verify(!cover.swapping);
    }

    function test_softwareCoverReleasesOldImage() {
        const skin = skinWith({ type: "cover", x: 0, y: 0, w: 60, h: 60, props: {} });
        const r = createTemporaryObject(rendererComp, tc, { skin, forceDemo: true });
        const find = x => x.isImageLoaded ? x : x.children.map(find).find(c => !!c);
        const canvas = find(r.hostAt(0).content);
        canvas.visible = true;
        const first = r.now.artUrl;
        tryVerify(() => canvas.isImageLoaded(first));
        r.now.act("next");
        tryVerify(() => canvas.isImageLoaded(r.now.artUrl));
        verify(!canvas.isImageLoaded(first));
    }

    // "Reduce motion": decorations keep still (nothing floats, spins, drifts or waves, the music
    // doesn't move or grow anything), while the music can still fade things and breathing stays.
    function test_reduceMotionKeepsDecorationsStill() {
        const skin = { canvas: { width: 300, height: 120 }, elements: [
            { type: "text", x: 10, y: 10, w: 100, h: 30, props: { text: "hi" }, anim: { type: "float", speed: 4 },
              react: { source: "bass", scale: 1, rotate: 20, bounce: 10, opacity: 0.5 } },
            { type: "cover", x: 120, y: 10, w: 60, h: 60, props: { spin: true, spinSeconds: 1 } },
            { type: "liquid", x: 190, y: 10, w: 50, h: 60, props: { speed: 5 } },
            { type: "particles", x: 10, y: 50, w: 100, h: 60, props: { rate: 30 } },
            { type: "text", x: 250, y: 10, w: 40, h: 30, props: { text: "b" }, anim: { type: "breathe", speed: 4 } }
        ] };
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, forceDemo: true, running: true, reduceMotion: true });
        const text = r.hostAt(0), cover = r.hostAt(1).content, liquid = r.hostAt(2).content, particles = r.hostAt(3).content;
        const breathing = r.hostAt(4);
        tryVerify(() => r.now.playing, 10000, "the sample song plays");
        const angles = () => cover.children.map(c => c.rotation);
        const before = { phase: text.phase, angles: angles(), time: liquid.time, breath: breathing.phase };
        wait(300);
        compare(text.animType, "none");
        compare(text.phase, before.phase);
        compare(text.animY, 0);
        compare(text.rotation, 0);
        compare(text.scale, 1);
        compare(text.rc.opacity, 0.5); // the music still fades it
        compare(angles(), before.angles, "the cover doesn't spin");
        compare(liquid.time, before.time, "the liquid is still");
        verify(!particles.moves, "the particles stay where they are");
        tryVerify(() => breathing.phase !== before.breath, 10000, "breathing (a fade) stays");

        // The same player with motion: all of it moves (the checks above can see motion).
        r.reduceMotion = false;
        const moving = { phase: text.phase, angles: JSON.stringify(angles()), time: liquid.time };
        tryVerify(() => text.phase !== moving.phase, 10000, "it floats");
        tryVerify(() => JSON.stringify(angles()) !== moving.angles, 10000, "the cover spins");
        tryVerify(() => liquid.time !== moving.time, 10000, "the liquid moves");
        verify(particles.moves);
    }

    // "Only animate when it should": pausing keeps the pose, resuming goes on from there (no jump).
    function test_animationsPauseWithoutJumping() {
        const el = { type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" }, anim: { type: "float", speed: 1 } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el), running: true });
        const host = r.hostAt(0);
        verify(host);
        tryVerify(() => host.phase > 0.05, 10000);
        r.running = false;
        const frozen = host.phase;
        wait(200);
        compare(host.phase, frozen); // still while paused
        r.running = true;
        wait(60);
        verify(host.phase >= frozen, "resumed from " + frozen + ", now " + host.phase); // no restart from 0
    }

    function test_marqueeEdges() {
        failOnWarning(/.*/);
        const el = { type: "text", x: 20, y: 20, w: 120, h: 28, props: { text: "█".repeat(32), color: "#000000", size: 20, align: "center" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el), running: false });
        const line = r.hostAt(0).content;
        compare(line.fadeLeft, 0);
        compare(line.fadeRight, line.fadeSize);
        wait(80);
        if (line.canShade) {
            const img = grabImage(r);
            const k = img.width / r.width;
            // On some platforms the test window composites onto white.
            const alpha = x => {
                const c = img.pixel(Math.floor(x * k), Math.floor(34 * k));
                return c.a * (1 - c.r);
            };
            verify(alpha(22) > 0.9 && alpha(128) > 0.9, "solid at the start and before the fade");
            verify(alpha(134) > 0.2 && alpha(134) < 0.8 && alpha(139) < 0.2, "soft right edge");
        }
        line.scrollPosition = 0.5;
        compare(line.fadeLeft, line.fadeSize);
        compare(line.fadeRight, line.fadeSize);
        line.scrollPosition = 1;
        compare(line.fadeLeft, line.fadeSize);
        compare(line.fadeRight, 0);
        const rtl = Object.assign({}, el, { rotation: 90, props: { text: "שלום ".repeat(12), align: "center" } });
        const rotated = createTemporaryObject(rendererComp, tc, { skin: skinWith(rtl), running: false });
        compare(rotated.hostAt(0).content.fadeLeft, line.fadeSize);
        compare(rotated.hostAt(0).content.fadeRight, 0);
        line.width = line.textWidth + 10;
        compare(line.fadeLeft, 0);
        compare(line.fadeRight, 0);
        compare(line.scrollPosition, 0);
    }

    // A display shows whole letters: a long title goes by letter after letter, without a soft edge.
    FontLoader { id: pixelFont; source: "qrc:/fonts/DepartureMono-Regular.ttf" }
    FontLoader { id: teletextFont; source: "qrc:/fonts/Bedstead.ttf" }
    FontLoader { id: cjkFont; source: "qrc:/fonts/NecoPixel.ttf" }
    function test_displaysScrollByTheLetter() {
        failOnWarning(/.*/);
        tryCompare(pixelFont, "status", FontLoader.Ready);
        const line = (props, w = 103) => createTemporaryObject(rendererComp, tc, { running: false, skin: skinWith({ type: "text", x: 10, y: 10, w: w, h: 24,
            props: Object.assign({ text: "A title far too long for it", font: pixelFont.font.family, size: 11 }, props) }) }).hostAt(0).content;
        const t = line({});
        verify(t.steps);
        compare(t.cell, 7);
        compare(t.laneWidth, 98);
        compare(t.fadeRight, 0);
        for (let at = 0; at <= 1; at += 0.04) {
            t.scrollPosition = at;
            fuzzyCompare(t.offset / t.cell, Math.round(t.offset / t.cell), 0.001);
        }
        t.scrollPosition = 1;
        fuzzyCompare(t.naturalWidth + t.offset, t.laneWidth, 0.01); // it ends with its last letter
        // What fits but for a hair stays still, and loses no letter.
        verify(!line({ text: "P100" }, 27.7).scrolling);
        compare(line({}, 34.7).laneWidth, 35);
        // Letters of another width (here two that make one) move as in any other face.
        const mixed = line({ text: "Un cafe\u0301 far too long for it" });
        verify(mixed.scrolling && !mixed.steps);
        const other = line({ font: "" });
        verify(other.scrolling && !other.steps);
        compare(other.laneWidth, 103);
        compare(other.fadeRight, other.fadeSize);
    }

    // The dots of a pixel font cover whole pixels, all along a title: none of them half lit.
    function test_dotsOfPixelFontsAreWhole_data() {
        return [
            { tag: "small", font: "Departure Mono", size: 11, text: "The Blue Danube, J. Strauss" },
            { tag: "large", font: "Departure Mono", size: 22, text: "Blue Danube II" },
            { tag: "Japanese", font: "Neco Pixel", size: 11, text: "夜に駆けるヨルシカ盗作" },
            { tag: "teletext", font: "Bedstead", size: 20, text: "EFHILTEFHILTEFHI" } // (no slanted lines)
        ];
    }
    function test_dotsOfPixelFontsAreWhole(data) {
        if (Screen.devicePixelRatio !== 1 || Qt.platform.os !== "linux")
            skip("a dot is a whole number of pixels at 100 %");
        tryVerify(() => [pixelFont, teletextFont, cjkFont].every(f => f.status === FontLoader.Ready));
        const text = { type: "text", x: 0, y: 0, w: 200, h: 40, props: { text: data.text, font: data.font, size: data.size, color: "#ffffffff", transition: "none" } };
        const page = createTemporaryObject(blackPage, tc, { skin: skinWith(text) });
        tryVerify(() => { const i = grabImage(page); return countIn(i, (c) => c.r > 0.97) > 60; }, 5000, "the text is there");
        compare(countIn(grabImage(page), (c) => c.r > 0.05 && c.r < 0.9), 0);
    }
    function countIn(img, which) {
        let n = 0;
        for (let y = 0; y < img.height; ++y)
            for (let x = 0; x < img.width; ++x)
                if (which(img.pixel(x, y)))
                    ++n;
        return n;
    }
    Component {
        id: blackPage
        Rectangle {
            property alias skin: shown.skin
            color: "black"
            width: 200
            height: 80
            SkinRenderer { id: shown; width: 200; height: 80 }
        }
    }

    // A font without italics of its own is slanted, and stays as heavy as it was.
    FontLoader { id: uprightFont; source: "qrc:/fonts/Manrope.ttf" }
    function test_slantedLettersKeepTheirWeight() {
        tryCompare(uprightFont, "status", FontLoader.Ready);
        const ink = (weight, italic) => {
            const page = createTemporaryObject(blackPage, tc, { skin: skinWith({ type: "text", x: 0, y: 10, w: 200, h: 50,
                props: { text: "Hillbilly", font: "Manrope", size: 40, weight: weight, italic: italic, color: "#ffffffff", transition: "none" } }) });
            let sum = 0;
            tryVerify(() => {
                const img = grabImage(page);
                sum = 0;
                for (let y = 0; y < img.height; ++y)
                    for (let x = 0; x < img.width; ++x)
                        sum += img.pixel(x, y).r;
                return sum > 200;
            }, 5000);
            page.visible = false; // (they are all in the same place)
            return sum;
        };
        const normal = ink(400, false), heavy = ink(800, false);
        verify(heavy > normal * 1.3, normal + " and " + heavy);
        fuzzyCompare(ink(400, true) / normal, 1, 0.12);
        fuzzyCompare(ink(800, true) / heavy, 1, 0.12);
    }

    // Sharp text: hinted native glyphs when nothing transforms it, curves when zoomed or moving.
    function test_textPicksCrispRendering() {
        const el = { type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "Sharp" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el) });
        compare(r.hostAt(0).content.renderType, Text.NativeRendering);
        r.pixelScale = 1.5;
        compare(r.hostAt(0).content.renderType, Text.CurveRendering);
        r.pixelScale = 1;
        const moving = Object.assign({}, el, { anim: { type: "sway" } });
        const r2 = createTemporaryObject(rendererComp, tc, { skin: skinWith(moving) });
        compare(r2.hostAt(0).content.renderType, Text.CurveRendering);
    }

    // Glow is drawn behind the element (the element itself is never turned into a texture).
    function test_glowIsBehindAndElementStaysLive() {
        const el = { type: "text", x: 20, y: 20, w: 150, h: 30, props: { text: "Glow" }, fx: { glow: 0.6, glowColor: "#ffff00ff" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el) });
        const host = r.hostAt(0);
        verify(host.wantsGlow);
        verify(!host.layer.enabled);
        // Magenta halo just outside the text box, where the element itself draws nothing.
        tryVerify(() => grabImage(r).pixel(15, 35).a > 0.02, 10000, "glow visible outside the element");
    }

    // Album art always fits its element, whatever the zoom (it used to come out too big or too
    // small, depending on the texture's pixel size).
    Component {
        id: zoomedComp
        Item {
            property alias renderer: r
            property real zoom: 1
            scale: zoom
            transformOrigin: Item.TopLeft
            SkinRenderer { id: r; demo: true; pixelScale: parent.zoom }
        }
    }
    function test_albumArtFitsAtAnyZoom_data() {
        return [{ tag: "1x", zoom: 1 }, { tag: "2x", zoom: 2 }, { tag: "0.6x", zoom: 0.6 }];
    }
    function test_albumArtFitsAtAnyZoom(data) {
        if (tc.GraphicsInfo.api === GraphicsInfo.Software)
            skip("needs a GPU renderer (set QT_QUICK_BACKEND=rhi)");
        const asset = Skins.fileToAsset(Qt.resolvedUrl("../data/fit-test.png"));
        verify(asset.ok, "test image");
        const skin = skinWith({ type: "cover", x: 0, y: 0, w: 80, h: 80, props: { shape: "rounded", radius: 0, placeholderImage: "asset:fit.png" } });
        skin.assets["fit.png"] = asset.data;
        const box = createTemporaryObject(zoomedComp, tc, { zoom: data.zoom });
        box.renderer.now.demoSays = { art: "" }; // a song without a cover
        box.renderer.skin = skin;
        eventually(() => {
            // Grab the whole stage: the zoom is part of what ends up on screen.
            const img = grabImage(tc);
            const k = data.zoom * img.width / tc.width;
            // The red border must be at all four edges: the whole picture is visible, not zoomed in or out.
            for (const [x, y] of [[40, 3], [77, 40], [40, 77], [3, 40]]) {
                const c = img.pixel(Math.floor(x * k), Math.floor(y * k));
                if (!(c.r > 0.7 && c.b < 0.4))
                    return data.tag + ": border at " + x + "," + y + " is " + c;
            }
            const mid = img.pixel(Math.floor(40 * k), Math.floor(40 * k));
            return mid.b > 0.6 && mid.r < 0.4 ? "" : data.tag + ": inside is " + mid;
        });
    }

    // A picture fill (image or blurred album art) keeps filling its frame when the player is
    // resized, not just the dimmed, semi-transparent layer on top of it.
    function test_pictureFillFollowsResize_data() {
        return [{ tag: "designed", w: 200, h: 80 }, { tag: "wider", w: 320, h: 80 }, { tag: "taller", w: 200, h: 140 },
                { tag: "smaller", w: 150, h: 60 }];
    }
    function test_pictureFillFollowsResize(data) {
        if (tc.GraphicsInfo.api === GraphicsInfo.Software)
            skip("needs a GPU renderer (set QT_QUICK_BACKEND=rhi)");
        const asset = Skins.fileToAsset(Qt.resolvedUrl("../data/fit-test.png"));
        verify(asset.ok, "test image");
        const skin = skinWith({ type: "frame", x: 0, y: 0, w: 200, h: 80, pin: { h: "stretch", v: "stretch" },
                                props: { shape: "rect", radius: 0, fillType: "image", fillImage: "asset:fit.png", fillBlur: 0,
                                         fillDim: 0, strokeType: "none" } });
        skin.assets["fit.png"] = asset.data;
        skin.window = { resize: "free" };
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        wait(120);
        r.viewWidth = data.w;
        r.viewHeight = data.h;
        wait(250);
        eventually(() => {
            const img = grabImage(tc);
            const k = img.width / tc.width;
            const mid = img.pixel(Math.floor(data.w / 2 * k), Math.floor(data.h / 2 * k));
            return mid.a > 0.95 && mid.b > 0.5 && mid.r < 0.4 ? "" : data.tag + ": the middle is " + mid;
        });
    }
    // Pictures come from the disk and effects a frame later: `check` returns "" once it holds, or
    // what is still wrong.
    function eventually(check) {
        let why = check();
        for (const t0 = Date.now(); why !== "" && Date.now() - t0 < 10000; why = check())
            wait(30);
        verify(why === "", why);
    }

    // Without shaders the player itself stays on screen through a click or a song change.
    function test_softwarePlayerStaysVisible_data() {
        return [{ tag: "song", song: true }, { tag: "click", song: false }];
    }
    function test_softwarePlayerStaysVisible(data) {
        if (tc.GraphicsInfo.api !== GraphicsInfo.Software)
            skip("software renderer only");
        const skin = JSON.parse(Skins.loadSkin("builtin:card"));
        skin.window = { songChange: "none", clickEffect: "ripple" };
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        tryVerify(() => colorsIn(r) > 3, 5000);
        if (data.song)
            r.songFx("flash");
        else
            r.clickFx(r.mapToItem(null, 40, 20), "#ff8fc7");
        wait(60);
        verify(colorsIn(r) > 3);
    }

    // Every song-change and click effect runs without a single QML warning.
    function test_everyPlayerEffectRuns() {
        failOnWarning(/.*/);
        const el = { type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el) });
        const song = ["ripple", "pulse", "pop", "bounce", "jelly", "shake", "spin", "shine", "flash", "colorwave", "wave", "zoomblur",
                      "split", "glitch", "flicker", "pixelate", "sparkles", "hearts", "stars", "notes"];
        for (const e of song) {
            r.songFx(e);
            wait(40);
        }
        const click = ["ripple", "ring", "glow", "shine", "sparkles", "hearts", "stars", "notes"];
        for (const c of click) {
            r.skin = Object.assign({}, r.skin, { window: { clickEffect: c } });
            r.clickFx(r.mapToItem(null, 40, 20), "#ff8fc7");
            wait(40);
        }
        wait(1300); // everything finishes and cleans up after itself
    }

    // Every text transition plays when the text changes with the song, then settles.
    function test_everyTextTransitionPlays_data() {
        return ["fade", "slide", "slidedown", "slideleft", "slideright", "zoom", "zoomout", "blur", "flip", "bounce", "typewriter",
                "scramble", "wave"].map(t => ({ tag: t, kind: t }));
    }
    function test_everyTextTransitionPlays(data) {
        failOnWarning(/.*/);
        const skin = skinWith({ type: "text", x: 10, y: 10, w: 180, h: 30, props: { text: "{title}", transition: data.kind, transitionTime: 300 } });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        const t = r.hostAt(0).content;
        wait(50);
        const first = r.now.title;
        r.now.act("next"); // the sample player moves on to its next song
        verify(r.now.title !== first);
        tryVerify(() => t.moving, 10000, "starts");
        compare(t.leavingStr, first);
        tryVerify(() => !t.moving, 10000, "settles");
        compare(t.shownStr, r.now.title);
    }

    // A line that doesn't fit its box doesn't wave (its letters would run out of it): it fades in
    // whole, cut short like it stays.
    function test_waveStaysInItsBox_data() {
        return [
            { tag: "fits", text: "Blue Monday", overflow: "elide", waves: true },
            { tag: "cut short", text: "A title that is far too long for the little box it has", overflow: "elide", waves: false },
            { tag: "scrolls", text: "A title that is far too long for the little box it has", overflow: "marquee", waves: false },
            { tag: "shrunk to fit", text: "A title that is too long for its box", overflow: "shrink", waves: true },
        ];
    }
    function test_waveStaysInItsBox(data) {
        failOnWarning(/.*/);
        const skin = skinWith({ type: "text", x: 10, y: 10, w: 180, h: 30, props: { text: "{title}", transition: "wave", transitionTime: 1200, overflow: data.overflow } });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        const t = r.hostAt(0).content, row = findChild(t, "wave");
        verify(row);
        wait(50);
        r.now.demoSays = { title: data.text };
        tryVerify(() => t.moving, 10000, "starts");
        compare(row.visible, data.waves);
        verify(row.width * row.fitK <= t.width + 1, "as wide as " + row.width * row.fitK);
        tryVerify(() => !t.moving, 10000, "settles");
        verify(!row.visible);
    }

    // The browser behind an HTML layer is only started for one that has to be seen: not by a
    // gallery card at rest, nor by a layer that is switched off or hasn't shown up yet.
    function test_htmlLayerStartsWhenSeen() {
        const layer = { type: "html", x: 0, y: 0, w: 60, h: 40, props: { html: "<p>hi</p>" } };
        const card = createTemporaryObject(rendererComp, tc, { skin: skinWith(layer), preview: true });
        verify(!card.hostAt(0).webWanted);
        card.hovered = true;
        verify(card.hostAt(0).webWanted);
        card.hovered = false;
        verify(!card.hostAt(0).webWanted);

        verify(createTemporaryObject(rendererComp, tc, { skin: skinWith(layer) }).hostAt(0).webWanted);
        const hidden = createTemporaryObject(rendererComp, tc, { skin: skinWith(layer), active: false });
        verify(!hidden.hostAt(0).webWanted); // the whole player is out of sight
        hidden.active = true;
        verify(hidden.hostAt(0).webWanted);
        hidden.active = false;
        verify(hidden.hostAt(0).webWanted);

        const player = createTemporaryObject(rendererComp, tc, { skin: skinWith(Object.assign({ show: "hover" }, layer)) });
        wait(250); // (it fades out)
        const late = createTemporaryObject(rendererComp, tc, { skin: skinWith(Object.assign({}, layer, { visible: false })) });
        verify(!late.hostAt(0) || !late.hostAt(0).webWanted);
        player.hovered = true;
        tryVerify(() => player.hostAt(0).webWanted, 10000);
        player.hovered = false;
        wait(250);
        verify(player.hostAt(0).webWanted); // it stays ready for the next time
    }

    // However far you zoom in, a big layer doesn't take hundreds of megabytes.
    function test_zoomedInLayersHaveALimit() {
        const skin = skinWith({ type: "frame", x: 0, y: 0, w: 1800, h: 1000, props: { shape: "rect" } });
        skin.canvas = { width: 1800, height: 1000 };
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, pixelScale: 8 });
        const k = r.hostAt(0).content.texScale;
        verify(k * k * 1800 * 1000 <= 3840 * 2160 * 1.001, "at " + k);
    }

    // "Wrap and shrink to fit": as big as the box allows, up to the size asked for. Words stay
    // whole, and only a text too long for even the smallest size ends in "…".
    function test_fitWrapsAndShrinks_data() {
        return [
            { tag: "short: as big as asked", text: "Odeon", big: true, rows: 1 },
            { tag: "long: smaller, on several rows", text: "In the Hall of the Mountain King" },
            { tag: "one long word: smaller, in one piece", text: "Unbelievableness", rows: 1 },
            { tag: "japanese breaks between letters", text: "荒城の月と春の海とさくらさくら" },
            { tag: "far too long: the smallest, cut", text: "Peer Gynt Suite No. 1 ".repeat(20), smallest: true, cut: true },
            { tag: "an address: broken rather than cut off", text: "https://example.org/" + "a".repeat(40), anywhere: true }
        ];
    }
    function test_fitWrapsAndShrinks(data) {
        failOnWarning(/.*/);
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 10, y: 10, w: 160, h: 56,
            props: { text: data.text, overflow: "fit", size: 30, minSize: 10 } }) });
        const t = r.hostAt(0).content, copy = t.fitted;
        verify(copy);
        verify(data.big ? t.fontSize === 30 : t.fontSize < 30, "size " + t.fontSize);
        verify(data.smallest ? t.fontSize === 10 : t.fontSize > 10, "size " + t.fontSize);
        if (data.rows)
            compare(copy.lineCount, data.rows);
        else
            verify(copy.lineCount > 1, "rows " + copy.lineCount);
        compare(copy.truncated, !!data.cut);
        compare(copy.wrapMode, data.anywhere ? Text.Wrap : Text.WordWrap);
        verify(copy.contentWidth <= 160.5 && copy.contentHeight <= 56.5, "inside its box: " + copy.contentWidth + " x " + copy.contentHeight);
    }

    // The editor changes the face of a title that is on screen: its size is worked out again, once.
    function test_fittedTitleTakesAnotherFace() {
        failOnWarning(/.*/);
        const title = { type: "text", x: 10, y: 5, w: 180, h: 60, props: { text: "The quick brown fox jumps over it", overflow: "fit", size: 40, minSize: 8, font: "Libre Franklin", weight: 400 } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(title), editMode: true });
        const sizes = [];
        for (const change of [{}, { weight: 900 }, { font: "League Gothic" }, { italic: true }, { spacing: 6 }, { lineHeight: 1.6 }, { font: "Departure Mono", weight: 400, italic: false, spacing: 0, lineHeight: 1 }]) {
            Object.assign(title.props, change);
            r.skin.elements[0] = JSON.parse(JSON.stringify(title));
            r.rev++;
            waitForRendering(r);
            const line = r.hostAt(0).content;
            verify(line.fontSize <= 40 && line.fontSize >= 8);
            sizes.push(Math.round(line.fontSize * 10) / 10);
        }
        verify(new Set(sizes).size > 4, "each face has a size of its own: " + sizes);
    }

    function test_fitRevealsOnlyCutTextOnHover() {
        failOnWarning(/.*/);
        const el = { type: "text", x: 10, y: 10, w: 160, h: 56,
                     props: { text: "{title}", overflow: "fit", size: 30, minSize: 12, transition: "none", valign: "top" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el), forceDemo: true });
        const t = r.hostAt(0).content;
        r.now.demoSays = { title: "Peer Gynt Suite ".repeat(12) };
        verify(t.fitted.truncated && !t.scrolling);
        r.hovered = true;
        verify(t.scrolling && t.travelWidth > 500);
        compare(t.fontSize, 30);
        r.hovered = false;
        verify(!t.scrolling);
        compare(t.fontSize, 12);
        r.reduceMotion = true;
        r.hovered = true;
        verify(!t.scrolling);
        r.running = false;
        r.preview = true;
        r.reduceMotion = false;
        verify(!t.scrolling);
        r.running = true;
        r.skin.elements[0] = Object.assign({}, el, { h: 22 });
        r.rev++;
        verify(t.scrolling && t.fontSize < 30 && t.fontSize >= 12, [t.scrolling, t.fontSize, t.height, t.travelWidth].join(" "));
        r.now.demoSays = { title: "Odeon" };
        verify(!t.scrolling && !t.fitted.truncated);
        const size = t.fontSize;
        r.hovered = false;
        compare(t.fontSize, size);
    }

    // ... and it goes from song to song like the others, at one size all along.
    function test_fitKeepsItsTransitions_data() { return test_everyTextTransitionPlays_data(); }
    function test_fitKeepsItsTransitions(data) {
        failOnWarning(/.*/);
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 10, y: 10, w: 90, h: 44,
            props: { text: "{title}", overflow: "fit", size: 34, minSize: 8, transition: data.kind, transitionTime: 300 } }) });
        const t = r.hostAt(0).content;
        wait(50);
        r.now.act("next");
        tryVerify(() => t.moving, 10000, "starts");
        const size = t.fontSize;
        while (t.moving) {
            compare(t.fontSize, size);
            wait(20);
        }
        compare(t.shownStr, r.now.title);
        compare(t.fontSize, size);
    }

    // Rows of ink in a picture of the player, as [first, last] (in its own pixels).
    function inkRows(r) {
        const img = grabImage(r), k = img.height / r.height;
        let first = -1, last = -1;
        for (let y = 0; y < img.height; ++y)
            for (let x = 0; x < img.width; x += 2)
                if (img.pixel(x, y).a * (1 - img.pixel(x, y).r) > 0.5) {
                    if (first < 0)
                        first = y / k;
                    last = y / k;
                    break;
                }
        return [first, last];
    }
    function test_verticalAlignment() {
        const rows = {};
        for (const valign of ["top", "middle", "bottom"]) {
            const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 10, y: 10, w: 180, h: 60,
                props: { text: "HHHH", size: 16, color: "#000000", valign: valign } }) });
            waitForRendering(r);
            rows[valign] = inkRows(r);
            r.visible = false; // (they are all in the same place)
        }
        verify(rows.top[0] > 9 && rows.top[1] < 30, "top " + rows.top);
        verify(Math.abs((rows.middle[0] + rows.middle[1]) / 2 - 40) < 4, "middle " + rows.middle);
        verify(rows.bottom[0] > 50 && rows.bottom[1] < 70, "bottom " + rows.bottom);
    }

    // A text that wraps stays in its box: the rows that don't fit give way to "…". One row is
    // always there, in a box a little lower than its letters too.
    function test_wrappedTextStaysInItsBox() {
        const make = (h, text) => createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 10, y: 10, w: 150, h: h,
            props: { text: text, size: 14, color: "#000000", overflow: "wrap", valign: "top" } }) });
        const wrapped = make(44, "HOLD THE LINE ".repeat(12));
        waitForRendering(wrapped);
        const rows = inkRows(wrapped);
        verify(rows[1] > 28 && rows[1] < 56, "two rows " + rows);
        wrapped.visible = false;
        const low = make(13, "HOLD");
        waitForRendering(low);
        verify(inkRows(low)[0] >= 0, "one row is always shown");
    }

    // A long title that comes up under the mouse starts from its beginning, and doesn't move
    // while nobody sees it.
    function test_hiddenMarqueeWaits() {
        const el = { type: "text", x: 10, y: 10, w: 60, h: 28, show: "hover", props: { text: "A title too long for its box, by far" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el) });
        const line = r.hostAt(0).content;
        verify(line.scrolling && !line.visible);
        line.scrollPosition = 0.4;
        wait(2600);
        compare(line.scrollPosition, 0.4);
        r.hovered = true;
        tryVerify(() => line.visible);
        compare(line.scrollPosition, 0);
        tryVerify(() => line.scrollPosition > 0, 10000, "then it scrolls");
    }

    function test_waveKeepsComplexAndLongTitlesTogether() {
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 0, y: 0, w: 180, h: 30,
            props: { text: "{title}", overflow: "elide", transition: "wave" } }) });
        const t = r.hostAt(0).content;
        for (const title of ["مرحبا", "🎶", "x".repeat(4096)]) {
            r.now.demoSays = { title: title };
            compare(t.transition, "slide");
            compare(t.shownStr, title);
        }
        r.now.demoSays = { title: "Odeon" };
        compare(t.transition, "wave");
        for (const kind of ["typewriter", "scramble"]) {
            const line = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 0, y: 0, w: 180, h: 30,
                props: { text: "{title}", transition: kind } }) });
            line.now.demoSays = { title: "🎶" };
            compare(line.hostAt(0).content.transition, "slide");
        }
    }

    // What comes with the song is shown letter by letter as it is, never read as markup (which
    // could fetch a picture from the net).
    function test_titlesAreNeverMarkup() {
        failOnWarning(/.*/);
        const evil = "<img src='http://127.0.0.1:9/x.png'><b>x</b>";
        for (const overflow of ["marquee", "elide", "wrap", "shrink", "fit"]) {
            const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 10, y: 10, w: 180, h: 60,
                props: { text: evil, size: 12, minSize: 12, overflow: overflow, transition: "typewriter" } }) });
            const t = r.hostAt(0).content;
            compare(t.shownStr, evil);
            verify(t.textWidth > 120, overflow + ": as wide as its letters (" + t.textWidth + ")");
        }
    }

    // Shown only with (or only without) lyrics: the sample song has them, a player with nothing
    // playing doesn't; in the editor the one being edited is there too, to be placed.
    function test_showsWithOrWithoutLyrics() {
        const skin = skinWith({ type: "text", x: 0, y: 0, w: 90, h: 30, show: "lyrics", props: { text: "words" } });
        skin.elements.push({ type: "text", x: 0, y: 40, w: 90, h: 30, show: "nolyrics", props: { text: "no words" } });
        const shown = (r) => [r.hostAt(0).shownNow, r.hostAt(1).shownNow];
        const made = (props) => createTemporaryObject(rendererComp, tc, Object.assign({ skin: JSON.parse(JSON.stringify(skin)) }, props));
        compare(shown(made({ forceDemo: true })), [true, false]);
        compare(shown(made({ demo: false })), [false, true]);
        compare(shown(made({ demo: false, preview: true })), [true, false]);
        compare(shown(made({ demo: false, editMode: true })), [false, true]);
        compare(shown(made({ demo: false, editMode: true, picked: 0 })), [true, true]);
    }

    // The same for a cover: what stands in for it, and what is only there beside it.
    function test_showsWithOrWithoutACover() {
        const skin = skinWith({ type: "text", x: 0, y: 0, w: 90, h: 30, show: "art", props: { text: "cover" } });
        skin.elements.push({ type: "text", x: 0, y: 40, w: 90, h: 30, show: "noart", props: { text: "no cover" } });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, forceDemo: true });
        compare([r.hostAt(0).shownNow, r.hostAt(1).shownNow], [true, false]);
        r.now.demoSays = { art: "" };
        compare([r.hostAt(0).shownNow, r.hostAt(1).shownNow], [false, true]);
    }

    // "Only while paused, hides on mouse hover": the sign that the music is paused makes room for the buttons.
    function test_showsOnlyWhilePausedAndAtRest() {
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 0, y: 0, w: 90, h: 30, show: "pausedrest", props: { text: "II" } }), forceDemo: true });
        for (const [playing, over, there] of [[true, false, false], [true, true, false], [false, false, true], [false, true, false]]) {
            r.now.demoPlaying = playing;
            r.hovered = over;
            compare(r.hostAt(0).shownNow, there, (playing ? "playing" : "paused") + (over ? ", under the mouse" : ""));
        }
    }

    // A text with a clock in it just switches (it changes every second).
    function test_clockTextsDontAnimate() {
        const skin = skinWith({ type: "text", x: 10, y: 10, w: 180, h: 30, props: { text: "{position} {title}", transition: "slide" } });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        const t = r.hostAt(0).content;
        wait(50);
        r.now.act("next");
        wait(60);
        verify(!t.moving);
    }

    // The editor changes the player in place and bumps `rev`: the renderer must follow every
    // edit at once (canvas size, effects…), not only after reopening it.
    function test_followsInPlaceEdits() {
        const skin = skinWith({ type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" } });
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        compare(r.designWidth, 200);
        compare(r.songEffect, "ripple");
        // (passing `skin` above made a copy: edit the renderer's own object, like the editor does)
        r.skin.canvas = { width: 260, height: 90 };
        r.skin.window = { songChange: "glitch", clickEffect: "hearts" };
        r.rev++;
        compare(r.designWidth, 260);
        compare(r.designHeight, 90);
        compare(r.width, 260);
        compare(r.songEffect, "glitch");
        compare(r.clickEffect, "hearts");
    }

    // A hostile skin (huge or tiny numbers) must neither allocate without bound nor crash: the
    // elements limit themselves, and loading the file clamps the numbers anyway.
    function hostileSkin() {
        return { format: "necos-miniplayer-skin", version: 2, meta: { name: "Hostile" }, canvas: { width: 300, height: 120 }, assets: {},
                 elements: [
                     { type: "progress", x: 0, y: 0, w: 4000, h: 10, props: { style: "dots", thickness: 0.0003 } },
                     { type: "particles", x: 0, y: 0, w: 300, h: 4000, props: { kind: "hearts", rate: 1e6, burstCount: 1e7, speed: 0.001 } },
                     { type: "text", x: 0, y: 0, w: 300, h: 40, props: { text: "big", size: 1e5 }, fx: { glow: 1, blur: 1e6 },
                       react: { source: "bass", scale: 1e6 }, anim: { type: "pulse", speed: 1e9 } },
                     { type: "cover", x: 0, y: 0, w: 80, h: 80, props: { spin: true, spinSeconds: 1e-5 } }
                 ] };
    }
    function checkHostile(r) {
        const dots = findChild(r.hostAt(0).content, "dots");
        verify(dots && dots.count <= 200, "at most 200 dots: " + (dots ? dots.count : "?"));
        const particles = r.hostAt(1).content;
        verify(particles.rate <= 120, "particle rate " + particles.rate);
        verify(particles.life <= particles.maxLife, "particle life " + particles.life);
        verify(particles.rate * particles.life / 1000 <= particles.maxAlive + 1, "live particles stay bounded");
        verify(r.hostAt(2).content.fontSize <= 400, "text size " + r.hostAt(2).content.fontSize);
        verify(r.hostAt(2).scale <= 3.5, "react scale " + r.hostAt(2).scale);
    }
    function test_hostileNumbersStayBounded() {
        // As is (the elements' own limits)...
        const raw = createTemporaryObject(rendererComp, tc, { skin: hostileSkin() });
        wait(300);
        checkHostile(raw);
        verify(grabImage(raw).width > 0);
        // ...and saved and loaded back (clamped by SkinManager).
        const id = Skins.saveSkin(JSON.stringify(hostileSkin()));
        verify(id !== "");
        const clean = JSON.parse(Skins.loadSkin(id));
        compare(clean.elements[0].props.thickness, 0.5);
        compare(clean.elements[1].props.rate, 120);
        compare(clean.elements[1].props.burstCount, 60);
        compare(clean.elements[2].fx.blur, 80);
        compare(clean.elements[2].anim.speed, 10);
        compare(clean.elements[3].props.spinSeconds, 0.2);
        const r = createTemporaryObject(rendererComp, tc, { skin: clean });
        wait(300);
        checkHostile(r);
        verify(grabImage(r).width > 0);
        verify(Skins.deleteSkin(id));
    }

    // Straight ends, and the line along the top or the bottom of its box (flush with the side of
    // the player): nothing is cut, the knob stays whole, and the whole box still takes the click.
    function progressSkin(props) {
        return { canvas: { width: 200, height: 24 }, elements: [{ type: "progress", x: 0, y: 0, w: 200, h: 24, props: Object.assign(
            { thickness: 6, knob: false, color: "#ffff0000", color2: "#ffff0000", track: "#ff0000ff" }, props) }] };
    }
    function test_inactiveProgressSkipsAnimation() {
        const r = createTemporaryObject(rendererComp, tc, { skin: progressSkin({}), forceDemo: true, running: false });
        r.now.demoPos = r.now.demoLength;
        compare(r.hostAt(0).content.shown, 1);
    }
    function progressAt(props, fraction) {
        const r = createTemporaryObject(rendererComp, tc, { skin: progressSkin(props), forceDemo: true });
        r.now.demoPlaying = false;
        r.now.demoPos = fraction * r.now.demoLength;
        const bar = r.hostAt(0).content;
        tryCompare(bar, "shown", fraction);
        tryCompare(bar, "waveAmp", 0);
        return { r: r, bar: bar, part: (name) => findChild(bar, name) };
    }
    // The first and the last row of the picture with something drawn in it. (It is a picture of the
    // window, which is white: whatever was drawn before goes out of the way.)
    function drawnRows(item) {
        const img = grabImage(item);
        item.visible = false;
        let first = -1, last = -1;
        for (let y = 0; y < img.height; ++y)
            for (let x = 0; x < img.width; ++x) {
                const c = img.pixel(x, y);
                if (c.r + c.g + c.b < 2) {
                    if (first < 0) first = y;
                    last = y;
                    break;
                }
            }
        return [first, last, img.height - 1];
    }
    function test_progressEnds() {
        const round = progressAt({}, 0);
        compare(round.part("track").radius, 3);
        tryCompare(round.part("played"), "width", 6); // room for its two round ends, even at the start
        round.r.visible = false;
        const straight = progressAt({ ends: "square" }, 0);
        compare(straight.part("track").radius, 0);
        tryCompare(straight.part("played"), "width", 0);
        straight.r.now.demoPos = straight.r.now.demoLength;
        tryCompare(straight.part("played"), "width", 200);
        const img = grabImage(straight.r);
        verify(Qt.colorEqual(img.pixel(0, 9), "#ff0000") && Qt.colorEqual(img.pixel(199, 14), "#ff0000"), "filled into its corners");
    }
    function test_progressAlongAnEdge_data() {
        const rows = [];
        for (const style of ["bar", "line", "glow", "wave", "dots", "segments"])
            for (const ends of ["round", "square"])
                rows.push({ tag: style + "-" + ends, style: style, ends: ends });
        return rows;
    }
    function test_progressAlongAnEdge(data) {
        failOnWarning(/.*/);
        const middle = drawnRows(progressAt({ style: data.style, ends: data.ends }, 0.4).r);
        const top = drawnRows(progressAt({ style: data.style, ends: data.ends, edge: "top" }, 0.4).r);
        const bottom = drawnRows(progressAt({ style: data.style, ends: data.ends, edge: "bottom" }, 0.4).r);
        const tall = middle[1] - middle[0];
        verify(middle[0] > 0 && middle[1] < middle[2], "in the middle: " + middle);
        if (data.style === "wave") { // paused, it is a straight line, with the room its crests need
            verify(top[0] < middle[0] && top[0] <= 6, "near the top: " + top);
            verify(bottom[1] > middle[1] && bottom[1] >= bottom[2] - 6, "near the bottom: " + bottom);
        } else {
            compare(top[0], 0);
            compare(bottom[1], bottom[2]);
        }
        verify(Math.abs(top[1] - top[0] - tall) <= 1 || data.style === "glow", "as tall as in the middle: " + top + " / " + middle);
        verify(Math.abs(bottom[1] - bottom[0] - tall) <= 1 || data.style === "glow", "as tall as in the middle: " + bottom + " / " + middle);
    }
    // While a song plays, a bar moves a pixel or two a second: it is drawn when there is something
    // to see, not with every frame. A click still glides there, and a hand is followed at once.
    SignalSpy { id: frames; signalName: "frameSwapped" }
    function test_progressAtRestIsDrawnNowAndThen_data() {
        return ["bar", "line", "glow", "ring", "dots", "segments"].map(style => ({ tag: style, style: style }));
    }
    function test_progressAtRestIsDrawnNowAndThen(data) {
        const r = createTemporaryObject(rendererComp, tc, { skin: progressSkin({ style: data.style, thickness: 3 }), forceDemo: true });
        const bar = r.hostAt(0).content;
        frames.target = tc.Window.window;
        wait(600); // (the colors of the sample cover come in)
        tryVerify(() => { frames.clear(); wait(400); return frames.count <= 8; }, 10000, "it comes to rest");
        const before = bar.shown;
        frames.clear();
        wait(1200);
        verify(frames.count <= 24, frames.count + " frames in 1.2 seconds");
        verify(bar.shown > before && bar.shown <= bar.frac, "it went on: " + before + " -> " + bar.shown);
        r.now.demoPlaying = false;
        r.now.seek(r.now.demoLength * 0.75);
        verify(bar.shown < 0.5, "a jump starts from where it was");
        tryCompare(bar, "shown", 0.75);
        if (data.style === "ring")
            return;
        mousePress(r, 40, 12);
        fuzzyCompare(bar.shown, (40 - bar.trackX) / bar.trackW, 0.01);
        mouseMove(r, 90, 12);
        fuzzyCompare(bar.shown, (90 - bar.trackX) / bar.trackW, 0.01);
        fuzzyCompare(r.now.scrub, bar.shown, 0.0001);
        mouseRelease(r, 90, 12);
        fuzzyCompare(bar.shown, (90 - bar.trackX) / bar.trackW, 0.01);
        compare(r.now.scrub, -1);
        mouseMove(tc, 800, 600);
    }
    function test_progressOnAnEdgeKeepsItsKnobAndItsClicks() {
        for (const edge of ["top", "bottom"])
            for (const style of ["bar", "line", "glow", "wave"]) {
                const p = progressAt({ edge: edge, ends: "square", style: style, knob: true, thickness: 3 }, 0.5);
                const knob = p.part("knob");
                mouseMove(p.r, 100, 12);
                tryVerify(() => knob.width > p.bar.knobSize * 1.1); // it grows under the mouse
                verify(knob.y >= 0 && knob.y + knob.height <= 24, edge + " " + style + ": the knob is whole, " + knob.y + " + " + knob.height);
                fuzzyCompare(knob.x + knob.width / 2, 100, 0.01);
                // Far from the line, but inside the box.
                mouseClick(p.r, 50, edge === "top" ? 22 : 2);
                fuzzyCompare(p.r.now.demoPos / p.r.now.demoLength, (50 - p.bar.trackX) / p.bar.trackW, 0.01);
                mouseMove(tc, 800, 600);
                p.r.destroy();
            }
    }

    // Every volume look draws, in both orientations, opened and closed, without a warning.
    // ---- pictures ----
    // (flat ones, small enough to write here)
    readonly property string redPicture: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAEElEQVR42mO8w4AATAxEcQAs2ADkTbGz2AAAAABJRU5ErkJggg=="
    readonly property string bluePicture: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR42mNkYLjDAANMDEgANwcAKyAA5MPv50AAAAAASUVORK5CYII="
    readonly property string stripes: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAgAAAAECAIAAAA8r+mnAAAAFklEQVR42mO8w4AAKgwIHhMDDkC6BACsUAHkIrV/aQAAAABJRU5ErkJggg==" // left half red, right half blue
    readonly property var grays: ({ // how dark → a picture that dark
        0.75: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR42mN0cHBggAEmBiSAmwMAJoQAyE4nHRoAAAAASUVORK5CYII=",
        0.5: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR42mNsaGhggAEmBiSAmwMATAQBiHvQRdYAAAAASUVORK5CYII=",
        0.25: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR42mPcv38/AwwwMSAB3BwAcO4CRRFNGMwAAAAASUVORK5CYII="
    })
    function needsShaders() {
        if (tc.GraphicsInfo.api === GraphicsInfo.Software)
            skip("needs a GPU renderer (set QT_QUICK_BACKEND=rhi)");
    }
    function show(el, assets) {
        const skin = skinWith(el);
        skin.assets = assets;
        skin.window = { songChange: "none" }; // (its ripple would be in the picture)
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, forceDemo: true });
        wait(200);
        return r;
    }
    // Calls f(pixel) for the pixels of an element, but the outermost.
    function eachPixel(r, el, f) {
        const img = grabImage(tc), k = img.width / tc.width;
        for (let y = Math.ceil((el.y + 2) * k); y < (el.y + el.h - 2) * k; ++y)
            for (let x = Math.ceil((el.x + 2) * k); x < (el.x + el.w - 2) * k; ++x)
                f(img.pixel(x, y));
    }

    // Printed in ink on paper, a gray comes out with as much ink as it is dark.
    function test_printedGraysKeepTheirDarkness_data() {
        const rows = [];
        for (const look of ["halftone", "dither"])
            for (const dark of [0.25, 0.5, 0.75])
                rows.push({ tag: look + " " + dark, look: look, dark: dark });
        return rows;
    }
    function test_printedGraysKeepTheirDarkness(data) {
        needsShaders();
        const el = { type: "sticker", x: 0, y: 0, w: 80, h: 80, props: { src: "asset:g", fit: "stretch", look: data.look, cell: 4, contrast: 1,
                                                                         ink: "#ff000000", paper: "#ffffffff" } };
        const r = show(el, { g: grays[data.dark] });
        eventually(() => {
            let ink = 0, n = 0;
            eachPixel(r, el, c => { ink += 1 - c.g; ++n; });
            return Math.abs(ink / n - data.dark) < 0.05 ? "" : "as dark as " + ink / n;
        });
    }

    // A cover in middle tones would print as one gray blot: its darkest part counts as black and its
    // lightest as white. What stands in for a missing cover is printed as it was drawn.
    function test_aPaleCoverPrintsWithMoreContrast() {
        needsShaders();
        const pale = String(Qt.resolvedUrl("../data/pale-cover.png"));
        const el = { type: "cover", x: 0, y: 0, w: 80, h: 60, props: { shape: "rect", radius: 0, look: "duotone", contrast: 1, transition: "none",
                                                                     ink: "#ff000000", paper: "#ffffffff", placeholderImage: "asset:p" } };
        const sides = (r) => {
            const sum = [0, 0], n = [0, 0], img = grabImage(r), k = img.width / r.width;
            for (let y = 10; y < 50; ++y)
                for (let x = 6; x < 74; ++x)
                    if (x < 34 || x > 46) {
                        const s = x < 40 ? 0 : 1;
                        sum[s] += img.pixel(Math.floor((el.x + x) * k), Math.floor((el.y + y) * k)).g;
                        ++n[s];
                    }
            return [sum[0] / n[0], sum[1] / n[1]];
        };
        const r = show(el, { p: Skins.fileToAsset(pale).data });
        r.now.demoSays = { art: pale };
        tryVerify(() => { const [dark, light] = sides(r); return Math.abs(dark - 0.25) < 0.03 && Math.abs(light - 0.75) < 0.03; }, 10000,
                  "stretched: " + sides(r));
        r.now.demoSays = { art: "" };
        tryVerify(() => { const [dark, light] = sides(r); return Math.abs(dark - 0.376) < 0.03 && Math.abs(light - 0.627) < 0.03; }, 10000,
                  "as drawn: " + sides(r));
    }

    function test_everyLookPrints_data() {
        return ["mono", "duotone", "halftone", "lines", "dither", "pixels", "mosaic"].map(l => ({ tag: l, look: l }));
    }
    function test_everyLookPrints(data) {
        needsShaders();
        failOnWarning(/.*/);
        const props = { look: data.look, ink: "#ff800000", paper: "#ffffff00", cell: 5 };
        const el = { type: "sticker", x: 0, y: 0, w: 80, h: 60, props: Object.assign({ src: "asset:p", fit: "stretch" }, props) };
        // The same picture as an image and as the cover of a song without one.
        const cover = { type: "cover", x: 0, y: 0, w: 80, h: 60, props: Object.assign({ shape: "rect", radius: 0, placeholderImage: "asset:p" }, props) };
        const inks = { duotone: true, halftone: true, lines: true, dither: true };
        for (const e of [el, cover]) {
            const r = show(e, { p: stripes });
            r.now.demoSays = { art: "" };
            wait(50);
            eventually(() => {
                let wrong = 0, n = 0;
                eachPixel(r, e, c => {
                    ++n;
                    // Greys have no color; inks and paper here have no blue; teletext has only pure colors.
                    const bad = data.look === "mono" ? Math.abs(c.r - c.b) > 0.02 || Math.abs(c.r - c.g) > 0.02 : inks[data.look] ? c.b > 0.02
                        : data.look === "mosaic" ? [c.r, c.g, c.b].some(v => v > 0.02 && v < 0.98) : c.g > 0.02;
                    if (bad) ++wrong;
                });
                // (where two blocks meet a pixel may hold some of both)
                return wrong <= (data.look === "mosaic" || data.look === "pixels" ? n * 0.05 : 0) ? "" : e.type + ": " + wrong + " of " + n;
            });
            r.destroy();
        }
    }

    // Tiles with a height of their own slide while the music plays, keep their place when it
    // stops and always fill the element.
    function test_tilesSlide() {
        const el = { type: "sticker", x: 0, y: 0, w: 90, h: 40, props: { src: "asset:t", fit: "tile", tileHeight: 20, pixelated: true, scrollX: -80, scrollY: 30 } };
        const r = show(el, { t: stripes }), s = r.hostAt(0).content;
        compare(s.tileK, 5);
        tryVerify(() => s.slideX > 0 && s.slideY > 0, 10000);
        for (let i = 0; i < 5; ++i) {
            const from = s.slideX;
            tryVerify(() => s.slideX !== from, 10000);
            fuzzyCompare(s.stripX / 5, Math.round(s.stripX / 5), 1e-6); // by whole pixels of its own
            verify(s.stripX <= 0 && s.stripX >= -40 && s.stripY <= 0 && s.stripY >= -20);
            let holes = 0;
            eachPixel(r, el, c => { if (c.a < 0.99) ++holes; });
            compare(holes, 0);
        }
        r.now.demoPlaying = false;
        const kept = [s.slideX, s.slideY];
        wait(150);
        compare([s.slideX, s.slideY], kept);
        r.now.demoPlaying = true;
        tryVerify(() => s.slideX !== kept[0], 10000);
        r.visible = false;
        const hidden = s.slideX;
        wait(150);
        compare(s.slideX, hidden);
        r.visible = true;
        tryVerify(() => s.slideX !== hidden, 10000);
        r.reduceMotion = true;
        const still = s.slideX;
        wait(150);
        compare(s.slideX, still);
    }

    // Tiles as they always were: at their own size, from the middle.
    function test_plainTilesStay() {
        const s = show({ type: "sticker", x: 0, y: 0, w: 90, h: 40, props: { src: "asset:t", fit: "tile" } }, { t: stripes }).hostAt(0).content;
        verify(!s.strip);
        compare(s.picture.width, 90);
        compare(s.picture.x, 0);
        compare(s.picture.horizontalAlignment, Image.AlignHCenter);
    }

    // A button made of pictures: one for each state, over its whole box, and one for pressed.
    function test_pictureButton() {
        const el = { type: "button", x: 10, y: 10, w: 80, h: 30, props: { action: "playpause", style: "plain", iconScale: 1, press: "none", hover: "none",
                     image: "asset:red", imageOn: "asset:red", imageDown: "asset:blue" } };
        const r = show(el, { red: redPicture, blue: bluePicture });
        const all = (want) => {
            let wrong = 0;
            eachPixel(r, el, c => { if ((want === "red" ? c.r : c.b) < 0.7) ++wrong; });
            return wrong === 0;
        };
        mouseMove(tc, 300, 300);
        verify(all("red"));
        mousePress(r, 12, 12); // (its corner counts too)
        tryVerify(() => all("blue"), 10000, "pressed");
        const playing = r.now.playing;
        mouseRelease(r, 12, 12);
        tryVerify(() => all("red"), 10000, "let go");
        compare(r.now.playing, !playing);
    }

    // A pressed picture that isn't there leaves the button as it was.
    function test_missingPressedPicture() {
        const el = { type: "button", x: 10, y: 10, w: 30, h: 30, props: { style: "plain", iconScale: 1, press: "none", image: "asset:red", imageDown: "asset:gone" } };
        const r = show(el, { red: redPicture });
        mousePress(r, 25, 25);
        verify(!r.hostAt(0).content.pressedImage);
        mouseRelease(r, 25, 25);
    }

    // A knob made of a picture turns from 7:30 to 4:30, like the drawn one.
    function test_pictureKnob() {
        const r = show({ type: "volume", x: 0, y: 0, w: 60, h: 60, props: { style: "knob", image: "asset:red" } }, { red: redPicture });
        const find = (i) => i.source !== undefined && String(i.source).endsWith(".png") && i.visible ? i : i.children.map(find).find(c => !!c);
        const knob = find(r.hostAt(0).content);
        verify(knob);
        for (const [volume, angle] of [[0, -135], [0.5, 0], [1, 135]]) {
            r.now.demoVolume = volume; // (the volume shown; the real one is left alone)
            tryCompare(knob, "rotation", angle, 10000);
        }
    }

    // The clock in pieces, written the way {time} is in each language.
    function test_clockPieces() {
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith({ type: "text", x: 0, y: 0, w: 80, h: 20, props: { text: "{hour}" } }), active: false });
        const n = r.now, before = Lang.language;
        n.clock = new Date(2026, 11, 31, 14, 5);
        Lang.language = "en";
        compare(n.format("{ampm}"), "PM");
        compare(n.format("{hour}|{minute}|{weekday}|{day}"), "2|05|Thursday|Thu");
        n.clock = new Date(2026, 11, 31, 0, 30);
        compare(n.format("{hour}:{minute} {ampm}"), "12:30 AM");
        Lang.language = "pt_BR";
        compare(n.format("{hour}:{minute}"), n.format("{time}"));
        compare(n.format("{ampm}"), "");
        compare(n.format("{weekday}"), "quinta-feira");
        compare(n.format("{day}"), "qui.");
        Lang.language = before;
    }

    // --render: the same player in any moment.
    Component { id: renderComp; RenderHost {} }
    function test_renderStates() {
        const skin = skinWith({ type: "text", x: 0, y: 0, w: 80, h: 20, show: "hover", props: { text: "{title}" } });
        const h = createTemporaryObject(renderComp, null, { skinJson: JSON.stringify(skin), song: { title: "A", artist: "B", album: "", art: "" },
                                                            at: 0.5, volume: 0.25, paused: true, hover: true });
        const n = h.player.now;
        compare([n.title, n.artist, n.album, n.artUrl], ["A", "B", "", ""]);
        verify(!n.playing);
        compare(n.position, n.length / 2);
        compare(n.positionNow(), n.length / 2);
        compare([n.volume, n.appVolume, n.muted], [0.25, 0.25, false]);
        verify(h.player.hostAt(0).shownNow);
        const plain = createTemporaryObject(renderComp, null, { skinJson: JSON.stringify(skin) });
        verify(plain.player.now.playing);
        verify(plain.player.now.title.length > 0);
        verify(!plain.player.hostAt(0).shownNow);
        // The end of the song is its end, not its beginning again.
        const end = createTemporaryObject(renderComp, null, { skinJson: JSON.stringify(skin), at: 1 });
        wait(600);
        compare(end.player.now.position, end.player.now.length);
    }

    function test_everyVolumeLookRuns_data() {
        const rows = [];
        for (const look of ["pill", "bubble", "slider", "knob", "bars"])
            for (const dir of ["up", "right"])
                rows.push({ tag: look + "-" + dir, look: look, dir: dir });
        return rows;
    }
    function test_everyVolumeLookRuns(data) {
        failOnWarning(/.*/);
        const vertical = data.look === "slider" && data.dir === "up";
        const el = { type: "volume", x: 40, y: 20, w: vertical ? 28 : (data.look === "slider" || data.look === "bars" ? 120 : 36),
                     h: vertical ? 120 : 36, props: { style: data.look, direction: data.dir, open: "always" } };
        const r = createTemporaryObject(rendererComp, tc, { skin: Object.assign(skinWith(el), { canvas: { width: 240, height: 180 } }) });
        const v = r.hostAt(0).content;
        compare(v.look, data.look);
        wait(350); // (never sets the level: that would change the real system volume)
        eventually(() => {
            const img = grabImage(r);
            let drawn = 0;
            for (let y = 20; y < 20 + el.h; y += 3)
                for (let x = 40; x < 40 + el.w; x += 3)
                    if (img.pixel(x, y).a > 0.1) drawn++;
            return drawn > 5 ? "" : data.tag + " drew only " + drawn;
        });
    }

    // A list that lets its particle cards go (the gallery, refreshed) must stop their particle
    // systems first: ticking on in a released card floods "Cannot create a component in an
    // invalid context".
    Component {
        id: particleListComp
        ListView {
            width: 300
            height: 600
            delegate: SkinRenderer {
                required property var modelData
                skin: modelData
                demo: true
                running: true
            }
        }
    }
    function test_releasedParticleCardsStopTicking() {
        failOnWarning(/.*/);
        const rows = [];
        for (const kind of ["hearts", "notes", "sparkle", "stars", "paws", "hearts"])
            rows.push(skinWith({ type: "particles", x: 0, y: 0, w: 200, h: 80, props: { kind: kind, rate: 120, speed: 60, direction: "up" } }));
        const lv = createTemporaryObject(particleListComp, tc);
        for (let i = 0; i < 5; ++i) {
            lv.model = rows.map(s => JSON.parse(JSON.stringify(s)));
            wait(200); // long enough for the hearts to be on their way
        }
        lv.model = [];
        wait(200);
    }
}
