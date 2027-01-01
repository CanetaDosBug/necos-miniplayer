import QtQuick
import QtTest
import Necos
import "qrc:/qt/qml/Necos/Paths.js" as Paths
import "qrc:/qt/qml/Necos/SvgPath.js" as SvgPath
import "qrc:/qt/qml/Necos/Schema.js" as Schema
import "qrc:/qt/qml/Necos/Layout.js" as Sizing
import "qrc:/qt/qml/Necos/HtmlEscape.js" as Escape

TestCase {
    id: tc
    name: "Engine"

    function test_everyShapeMakesAPath() {
        for (const shape of Paths.shapes) {
            const d = Paths.frame(shape, 300, 120, { radius: 20, bump: 14, sides: 6, inner: 0.5, strokeWidth: 2, t: 1, energy: 0.5 });
            verify(d.length > 10, shape);
            verify(/^M/.test(d), shape + " starts with M");
            verify(d.indexOf("NaN") < 0, shape + " has no NaN");
            verify(d.indexOf("Infinity") < 0, shape + " has no Infinity");
            // The path fits the box (with room for the border).
            // (arcs are left out: the "point ± radius" estimate overshoots on purpose)
            const b = SvgPath.bounds(SvgPath.parse(d).filter(c => c.c !== "A"));
            verify(b.x >= -1 && b.y >= -1 && b.x + b.w <= 301 && b.y + b.h <= 121, shape + " inside the box: " + JSON.stringify(b));
        }
    }

    // Every number the editor lets you pick must survive loading: SkinManager clamps element
    // numbers to its own table, which has to cover the editor's ranges (and know every field).
    function test_editorRangesFitTheLoadLimits() {
        const limits = Skins.numberLimits();
        const groups = [["fx", Schema.fxFields], ["react", Schema.reactFields], ["anim", Schema.animFields], ["follow", Schema.followFields]];
        for (const type of Schema.order)
            groups.push([type, Schema.types[type].fields]);
        for (const [group, fields] of groups) {
            const known = {};
            for (const f of fields) {
                if (f.t !== "num" && f.t !== "slider" && f.t !== "corners")
                    continue;
                known[f.k] = true;
                verify(f.min !== undefined && f.max !== undefined, group + "." + f.k + " has a range in the editor");
                const r = limits[group] ? limits[group][f.k] : undefined;
                verify(r !== undefined, group + "." + f.k + " is clamped on load");
                verify(r[0] <= f.min && r[1] >= f.max, group + "." + f.k + ": load range " + r + " covers the editor's " + f.min + ".." + f.max);
            }
            for (const k in limits[group])
                verify(known[k], group + "." + k + " is a numeric field of the editor");
        }
    }

    // Song titles go into the HTML element's <style> (--title) and markup ({title}): whatever
    // the title is, it stays text.
    function test_songTextCantEscapeTheHtmlDocument() {
        compare(Escape.cssString("</style><img src=x>"), "\"\\3c /style\\3e \\3c img src=x\\3e \"");
        const evil = "a\"b\\c</style>\n\r\t\u0000\u2028}<script>end";
        const css = Escape.cssString(evil);
        verify(css.indexOf("<") < 0 && css.indexOf(">") < 0, css);
        verify(!/[\u0000-\u001f\u2028\u2029]/.test(css), "no control characters");
        // Once its escapes are taken out, the string has no quote left that could end it early.
        const inner = css.slice(1, -1).replace(/\\[\s\S]/g, "");
        verify(inner.indexOf("\"") < 0 && inner.indexOf("\\") < 0, inner);
        verify(css.startsWith("\"") && css.endsWith("\""));
        compare(Escape.html("<b a=\"1\">'&"), "&lt;b a=&quot;1&quot;&gt;&#39;&amp;");
        compare(Escape.cssColor(Qt.rgba(1, 0, 0, 0.5)), "rgba(255,0,0,0.500)");
    }

    function test_tinyAndHugeSizesDoNotBreak() {
        for (const shape of Paths.shapes) {
            for (const [w, h] of [[1, 1], [4, 300], [2000, 2000]]) {
                const d = Paths.frame(shape, w, h, { radius: 500, bump: 500, sides: 40, inner: 0.1, strokeWidth: 30 });
                verify(d.indexOf("NaN") < 0 && d.indexOf("Infinity") < 0, shape + " " + w + "x" + h);
            }
        }
    }

    function test_svgParserHandlesAllCommands() {
        const cmds = SvgPath.parse("M10 10 h20 v20 H10 Z m5 5 c1 1 2 2 3 3 s4 4 5 5 q1 1 2 2 t3 3 a5 5 0 0 1 10 0 l-1-1z");
        compare(cmds[0].c, "M");
        compare(cmds[1].c, "L");
        compare(cmds[1].a[0], 30);   // h20 relativo
        compare(cmds[2].a[1], 30);   // v20 relativo
        const kinds = cmds.map(c => c.c).join("");
        compare(kinds, "MLLLZMCCQQALZ");
        // glued arc flags ("a1 1 0 011 1"), common in minified SVGs
        const arc = SvgPath.parse("M0 0a1 1 0 011 1");
        compare(arc[1].c, "A");
        compare(arc[1].a[3], 0);
        compare(arc[1].a[4], 1);
        compare(arc[1].a[5], 1);
        compare(arc[1].a[6], 1);
        compare(SvgPath.parse("this is not a path").length, 0);
    }

    function test_svgFitScalesIntoBox() {
        const d = SvgPath.fit("M0 0 L10 0 L10 10 Z", "0 0 10 10", 200, 100, false, 0);
        compare(d, "M0 0 L200 0 L200 100 Z");
        const kept = SvgPath.fit("M0 0 L10 0 L10 10 Z", "0 0 10 10", 200, 100, true, 0);
        compare(kept, "M50 0 L150 0 L150 100 Z");
        // Without a viewBox, the drawing's own bounds are used.
        compare(SvgPath.fit("M5 5 L15 5", "", 100, 10, false, 0), "M0 0 L100 0");
        compare(SvgPath.fit("", "", 10, 10, false, 0), "");
        // An arc only reaches as far as it goes round: two circles drawn with half-turn arcs
        // measure 90 × 40, not as if every arc were a whole ellipse around its end point.
        const two = SvgPath.parse("M5 50 A20 20 0 1 0 45 50 A20 20 0 1 0 5 50 Z M55 50 a20 20 0 1 0 40 0 a20 20 0 1 0 -40 0 z");
        const b = SvgPath.bounds(two);
        fuzzyCompare(b.x, 5, 0.01);
        fuzzyCompare(b.y, 30, 0.01);
        fuzzyCompare(b.w, 90, 0.01);
        fuzzyCompare(b.h, 40, 0.01);
        // A quarter turn stays in its quarter.
        const q = SvgPath.bounds(SvgPath.parse("M0 10 A10 10 0 0 1 10 0"));
        fuzzyCompare(q.w, 10, 0.01);
        fuzzyCompare(q.h, 10, 0.01);
        // Players made before format 3 keep the old measure (end point ± radius), and so their size.
        const old = SvgPath.bounds(SvgPath.parse("M0 10 A10 10 0 0 1 10 0"), true);
        compare([old.x, old.y, old.w, old.h], [0, -10, 20, 20]);
        compare(SvgPath.fit("M0 10 A10 10 0 0 1 10 0", "", 20, 20, false, 0, true), "M0 20 A10 10 0 0 1 10 10");
        compare(SvgPath.fit("M0 10 A10 10 0 0 1 10 0", "", 20, 20, false, 0), "M0 20 A20 20 0 0 1 20 0");
        // A new player is written in the format this app writes.
        compare(Schema.blankSkin("a", "b").version, Skins.formatVersion);
    }

    function test_linearGradientPoints() {
        const down = Paths.linearPoints(180, 100, 50);
        compare(Math.round(down.x1), 50); compare(Math.round(down.y1), 0);
        compare(Math.round(down.x2), 50); compare(Math.round(down.y2), 50);
        const right = Paths.linearPoints(90, 100, 50);
        compare(Math.round(right.x1), 0); compare(Math.round(right.x2), 100);
    }

    function test_schemaDefaultsAndCreate() {
        for (const type of Schema.order) {
            const t = Schema.types[type];
            verify(t.label && t.icon && t.description && t.short, type);
            const el = Schema.create(type, { width: 380, height: 150 });
            compare(el.type, type);
            verify(el.w > 0 && el.h > 0 && el.x >= 0 && el.y >= 0, type);
            for (const f of t.fields) {
                if (f.t === "hidden") // stored, but edited by another field (e.g. per-corner radii)
                    continue;
                verify(f.k && f.l && f.t, type + "." + f.k);
                verify(Schema.groups[Schema.groupOf(f)] !== undefined, type + "." + f.k + " belongs to a known group");
                // A default, or a rule that works it out from the other values (`auto`).
                verify(f.d !== undefined || typeof f.auto === "function", type + "." + f.k + " has a default");
                if (f.t === "enum") {
                    verify(f.opts.some(o => o[0] === f.d), type + "." + f.k + " default is one of the options");
                    for (const o of f.opts)
                        verify(typeof o[1] === "string" && o[1].length > 0, type + "." + f.k + "." + o[0] + " has a label");
                }
                if (f.when)
                    f.when(Schema.withDefaults(t.fields, {})); // must not throw
            }
        }
        compare(Schema.def("frame", "shape"), "rect"); // one rectangle with a corner radius (format 2)
        compare(Schema.def("does-not-exist", "x"), undefined);
    }

    // What "Add element" puts in brings no colors of its own: the album's, or plain light and dark.
    function test_newElementsTakeTheAlbumsColors() {
        const colorful = c => { const q = Qt.color(c); return Math.max(q.r, q.g, q.b) - Math.min(q.r, q.g, q.b) > 0.15; };
        for (const type of Schema.order) {
            const el = Schema.create(type, { width: 380, height: 150 });
            for (const f of Schema.types[type].fields) {
                const c = String(el.props[f.k] || "");
                if (f.t === "color" && c && !(f.when && !f.when(el.props)))
                    verify(c.startsWith("auto:") || !colorful(c), type + "." + f.k + " starts " + c);
                if (f.t === "code")
                    for (const hex of c.match(/#[0-9a-fA-F]{6}/g) || [])
                        verify(!colorful(hex), type + "." + f.k + " has " + hex);
            }
            verify(el.fx.glowColor.startsWith("auto:"), type);
        }
        // A player saved without one of these still looks as it did.
        const before = { frame: { fillType: "linear", fill: "#ee1d1a2b", fill2: "#ee2b2140", stroke2: "#ffb07cff" }, cover: { placeholder: "#ff8b5cf6" },
            lyrics: { color: "#ffffffff", otherColor: "#8cffffff", karaokeColor: "#ffff8fc7" }, progress: { color: "#ffff8fc7", color2: "#ffb07cff" },
            button: { activeColor: "#ffff8fc7" }, volume: { fillColor: "#ffff8fc7" }, visualizer: { color: "#ffff8fc7", color2: "#ff7dd3fc" },
            orb: { color: "#ffffb3d9", color2: "#ff8b5cf6" }, liquid: { color: "#ffff8fc7", color2: "#ff8b5cf6" },
            sticker: { src: "builtin:cat", color: "#ffffd6a5", color2: "#ffff8fab" }, particles: { kind: "sparkle", direction: "up" } };
        for (const type in before)
            for (const k in before[type])
                compare(Schema.def(type, k), before[type][k], type + "." + k);
    }

    // The shapes that aren't offered any more are still there for the players that have one.
    Component {
        id: imageRow
        FieldRow { width: 300; field: Schema.types.sticker.fields[0] }
    }
    function test_retiredShapes() {
        const offered = value => {
            const row = createTemporaryObject(imageRow, tc, { value: value });
            const list = (function find(i) { return i.valueRole === "value" ? i : Array.from(i.children).map(find).filter(Boolean)[0]; })(row);
            compare(list.currentValue, value);
            return list.model.map(o => o.value);
        };
        verify(offered("").indexOf("builtin:cat") < 0);
        verify(offered("builtin:heart").indexOf("builtin:cat") < 0);
        verify(offered("builtin:cat").indexOf("builtin:cat") > 0);
        verify(offered("builtin:moon").indexOf("builtin:moon") > 0);
        // The kitty, its options and its ears for the beat: as before for whoever has it, or never said.
        for (const props of [{}, { src: "builtin:cat" }]) {
            const p = Schema.withDefaults(Schema.types.sticker.fields, props);
            compare(Schema.types.sticker.fields.filter(f => ["speed", "beatSync", "color2"].indexOf(f.k) >= 0 && f.when(p)).length, 3);
            verify(Schema.usesAudio({ elements: [{ type: "sticker", props: props }] }));
        }
        verify(!Schema.usesAudio({ elements: [Schema.create("sticker", { width: 380, height: 150 })] }));
    }

    // Clocks get digits of the same width ("1:11" as wide as "0:58"), unless the player says
    // otherwise; other texts keep the font's own digits.
    function test_tabularDigitsForClocks() {
        verify(Schema.tabularDigits({ text: "{position} / {duration}" }));
        verify(Schema.tabularDigits({ text: "-{remaining}" }));
        verify(Schema.tabularDigits({ text: "{time}" }));
        verify(Schema.tabularDigits({ text: "{hour}" }) && Schema.tabularDigits({ text: "{minute}" }));
        verify(!Schema.tabularDigits({ text: "{title}" }));
        verify(!Schema.tabularDigits({ text: "{date}" }));
        verify(!Schema.tabularDigits({ tabular: false, text: "{time}" }));
        verify(Schema.tabularDigits({ tabular: true, text: "Track 1" }));
        const el = Schema.create("text", { width: 380, height: 150 });
        verify(!("tabular" in el.props), "new texts decide by their content, not a stored default");
    }

    function test_usesAudioAndVolume() {
        const quiet = { elements: [Schema.create("text", { width: 100, height: 50 })] };
        verify(!Schema.usesAudio(quiet));
        const vis = { elements: [Schema.create("visualizer", { width: 100, height: 50 })] };
        verify(Schema.usesAudio(vis));
        const hidden = { elements: [Object.assign(Schema.create("visualizer", { width: 100, height: 50 }), { visible: false })] };
        verify(!Schema.usesAudio(hidden));
        const vol = Schema.create("progress", { width: 100, height: 50 });
        vol.props.source = "volume";
        verify(Schema.usesVolume({ elements: [vol] }));
        verify(!Schema.usesVolume(quiet));
        // Following one of them counts too.
        const following = source => ({ elements: [Object.assign(Schema.create("text", { width: 100, height: 50 }), { follow: { source: source } })] });
        verify(Schema.usesAudio(following("vu")) && Schema.usesAudio(following("vuRight")));
        verify(!Schema.usesAudio(following("position")) && !Schema.usesAudio(following("volume")));
        verify(Schema.usesVolume(following("volume")) && !Schema.usesVolume(following("vu")));
    }

    // Zoomed in on, a layer is drawn sharp up to the pixels of a 4K screen, and no further.
    function test_texturesStayWithinReason() {
        compare(Sizing.textureScale(2, 300, 100), 2);
        compare(Sizing.textureScale(16, 0, 0), 16); // no size yet
        for (const [w, h] of [[2000, 1200], [4000, 20], [20, 4000], [600, 600]]) {
            const k = Sizing.textureScale(16, w, h);
            verify(k > 0 && k <= 16);
            verify(w * h * k * k <= 3840 * 2160 * 1.0001, w + "x" + h + " at " + k);
            verify(Math.max(w, h) * k <= 8192.001, w + "x" + h + " at " + k);
        }
    }

    // The clock only ticks for a player that shows the time.
    function test_usesClock() {
        const withText = t => ({ elements: [{ type: "text", props: { text: t } }] });
        for (const t of ["{time}", "{ampm}", "{hour}:{minute}", "It is {weekday}", "{day}", "{date}"])
            verify(Schema.usesClock(withText(t)), t);
        for (const t of ["{title}", "{position} / {duration}", "time", ""])
            verify(!Schema.usesClock(withText(t)), t);
        verify(!Schema.usesClock(null) && !Schema.usesClock({ elements: [{ type: "text" }] }));
    }

    // Lyrics are only looked up when a player shows them; album tint recolors color fields only.
    function test_lyricsUseAndColorKeys() {
        const lyr = Schema.create("lyrics", { width: 300, height: 120 });
        verify(Schema.usesLyrics({ elements: [lyr] }));
        verify(!Schema.usesLyrics({ elements: [Object.assign(Schema.create("lyrics", { width: 300, height: 120 }), { visible: false })] }));
        verify(!Schema.usesLyrics({ elements: [Schema.create("text", { width: 100, height: 50 })] }));
        verify(!Schema.usesLyrics(null));
        // (what shows only with or without them needs to know, too)
        verify(Schema.usesLyrics({ elements: [Object.assign(Schema.create("text", { width: 100, height: 50 }), { show: "nolyrics" })] }));
        verify(Schema.isColorKey("lyrics", "color") && Schema.isColorKey("lyrics", "karaokeColor"));
        verify(Schema.isColorKey("frame", "fill") && Schema.isColorKey("frame", "stroke2"));
        verify(!Schema.isColorKey("text", "text") && !Schema.isColorKey("frame", "shape") && !Schema.isColorKey("nope", "color"));
        // Texts and lyrics share their transitions.
        const textT = Schema.types.text.fields.find(f => f.k === "transition").opts;
        compare(Schema.types.lyrics.fields.find(f => f.k === "transition").opts, textT);
    }

    function test_cornersScaleDownLikeCss() {
        compare(Paths.corners(10, null, 100, 50), [10, 10, 10, 10]);
        compare(Paths.corners(0, [5, 10, 15, 20], 100, 100), [5, 10, 15, 20]);
        // 80 + 80 on a 100-wide side: everything shrinks by the same factor (100 / 160).
        const c = Paths.corners(0, [80, 80, 0, 0], 100, 100);
        compare(c[0], 50);
        compare(c[1], 50);
        const d = Paths.rounded(0, 0, 100, 60, [0, 20, 0, 10]);
        verify(d.indexOf("NaN") < 0);
        verify(/A20 20/.test(d) && /A10 10/.test(d), d);
    }

    function test_morphingShapesStayInTheBox() {
        const energy = [1, 0.8, 0.6, 0.4, 0.3, 0.2, 0.1, 1];
        for (const set in Paths.morphSets) {
            const forms = Paths.morphSets[set];
            for (let i = 0; i < forms.length; ++i) {
                for (const mix of [0, 0.5, 1]) {
                    const d = Paths.organic(0, 0, 300, 120, { from: forms[i], to: forms[(i + 1) % forms.length], mix: mix,
                                                              t: 2.3, energy: energy, wobble: 1, punch: 1 });
                    verify(d.indexOf("NaN") < 0 && d.indexOf("Infinity") < 0, set + " " + forms[i]);
                    const b = SvgPath.bounds(SvgPath.parse(d));
                    verify(b.x >= -2 && b.y >= -2 && b.x + b.w <= 302 && b.y + b.h <= 122,
                           set + " " + forms[i] + " → " + JSON.stringify(b));
                }
            }
        }
    }

    function test_constraintsPlaceElements() {
        const el = { x: 300, y: 20, w: 40, h: 40 };
        // Designed at 400×100, shown at 500×160.
        let r = Sizing.place(Object.assign({ pin: { h: "right", v: "bottom" } }, el), 400, 100, 500, 160);
        compare([r.x, r.y, r.w, r.h], [400, 80, 40, 40]);
        r = Sizing.place(Object.assign({ pin: { h: "stretch", v: "center" } }, el), 400, 100, 500, 160);
        compare([r.x, r.y, r.w, r.h], [300, 50, 140, 40]);
        r = Sizing.place(Object.assign({ pin: { h: "scale", v: "scale" } }, el), 400, 100, 800, 200);
        compare([r.x, r.y, r.w, r.h], [600, 40, 80, 80]);
        r = Sizing.place(el, 400, 100, 500, 160); // no constraints: stays put
        compare([r.x, r.y, r.w, r.h], [300, 20, 40, 40]);

        const skin = { canvas: { width: 300, height: 100 }, window: { resize: "free", minWidth: 200, maxWidth: 500, minHeight: 80, maxHeight: 300 } };
        const info = Sizing.resizeInfo(skin);
        compare(Sizing.clampSize(info, 1000, 10), [500, 80]);
        const zoom = Sizing.resizeInfo({ canvas: { width: 300, height: 100 }, window: { resize: "scale", maxWidth: 600 } });
        compare(Sizing.clampSize(zoom, 900, 0), [600, 200]); // zoom keeps the proportions
        compare(Sizing.resizeInfo({ canvas: { width: 300, height: 100 } }).mode, "fixed");
    }
}
