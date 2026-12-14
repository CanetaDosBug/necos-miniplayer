import QtQuick
import QtTest
import Necos
import "qrc:/qt/qml/Necos/Paths.js" as Paths
import "qrc:/qt/qml/Necos/SvgPath.js" as SvgPath
import "qrc:/qt/qml/Necos/Schema.js" as Schema

TestCase {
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
            verify(t.label && t.icon && t.description, type);
            const el = Schema.create(type, { width: 380, height: 150 });
            compare(el.type, type);
            verify(el.w > 0 && el.h > 0 && el.x >= 0 && el.y >= 0, type);
            for (const f of t.fields) {
                if (f.t === "hidden") // stored, but edited by another field (e.g. per-corner radii)
                    continue;
                verify(f.k && f.l && f.t, type + "." + f.k);
                verify(Schema.groups[Schema.groupOf(f)] !== undefined, type + "." + f.k + " belongs to a known group");
                verify(f.d !== undefined, type + "." + f.k + " has a default");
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
    }
}
