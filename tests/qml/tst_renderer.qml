import QtQuick
import QtTest
import Necos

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
        return Skins.listSkins().filter(s => s.builtin).map(s => ({ tag: s.id, id: s.id }));
    }
    function test_allBuiltinSkinsRender(data) {
        const skin = JSON.parse(Skins.loadSkin(data.id));
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        verify(r, "renderer created");
        compare(r.width, skin.canvas.width);
        compare(r.height, skin.canvas.height);
        wait(250);
        const img = grabImage(r);
        let opaque = 0;
        for (let y = 2; y < img.height; y += 7)
            for (let x = 2; x < img.width; x += 7)
                if (img.pixel(x, y).a > 0.05) opaque++;
        verify(opaque > 10, data.id + " drew pixels (" + opaque + ")");
    }

    function test_editModeAndRev() {
        const skin = JSON.parse(Skins.loadSkin("builtin:pixel-retro"));
        const r = createTemporaryObject(rendererComp, tc, { skin: skin, editMode: true });
        const before = skin.elements[0].w;
        skin.elements[0] = Object.assign({}, skin.elements[0], { w: before / 2 });
        r.rev++;
        wait(50);
        verify(r.now.title.length > 0);
        compare(r.now.format("{title} · {position}/{duration}").indexOf("{"), -1);
    }

    function test_nowPlayingTokens() {
        const r = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(Skins.loadSkin("builtin:fluffy-cloud")) });
        const n = r.now;
        verify(n.useDemo || n.live);
        compare(n.time(0), "0:00");
        compare(n.time(61000), "1:01");
        compare(n.time(3723000), "1:02:03");
        verify(/\d:\d\d/.test(n.format("{time}")));
        verify(n.format("{date}").length >= 4);
        compare(n.format("{nothing}"), "{nothing}");
        const c = n.color("auto:main/50");
        verify(Math.abs(c.a - 0.5) < 0.02);
        compare(n.color("#ff0000"), "#ff0000");
    }

    function test_blurHostsFound() {
        const r = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(Skins.loadSkin("builtin:frosted-glass")) });
        wait(50);
        compare(r.blurHosts().length, 1);
        const r2 = createTemporaryObject(rendererComp, tc, { skin: JSON.parse(Skins.loadSkin("builtin:neon-hud")) });
        compare(r2.blurHosts().length, 0);
    }

    function skinWith(el) {
        return { format: "necos-miniplayer-skin", version: 1, meta: { name: "t" }, canvas: { width: 200, height: 80 }, assets: {}, elements: [el] };
    }

    // "Only animate when it should": pausing keeps the pose, resuming goes on from there (no jump).
    function test_animationsPauseWithoutJumping() {
        const el = { type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" }, anim: { type: "float", speed: 1 } };
        const r = createTemporaryObject(rendererComp, tc, { skin: skinWith(el), running: true });
        const host = r.hostAt(0);
        verify(host);
        tryVerify(() => host.phase > 0.05, 2000);
        r.running = false;
        const frozen = host.phase;
        wait(200);
        compare(host.phase, frozen); // still while paused
        r.running = true;
        wait(60);
        verify(host.phase >= frozen, "resumed from " + frozen + ", now " + host.phase); // no restart from 0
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
        wait(100);
        const img = grabImage(r);
        // Magenta halo just outside the text box, where the element itself draws nothing.
        verify(img.pixel(15, 35).a > 0.02, "glow visible outside the element");
    }
}
