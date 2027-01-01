import QtQuick
import QtTest
import Necos
import "qrc:/qt/qml/Necos/Shelf.js" as Shelf

// The gallery: what is on the shelf and what you can do with it.
TestCase {
    id: tc
    name: "Gallery"
    width: 1100
    height: 760
    visible: true
    when: windowShown

    QtObject {
        id: toastStub
        property string last
        property bool lastError
        function show(msg, err) { last = msg; lastError = !!err; }
    }
    // Answers nothing by itself: the test does.
    QtObject {
        id: confirmStub
        property var asked: []
        function ask(msg, opts, yes, no) { asked = asked.concat([{ text: msg, yesText: opts.yes, yes: yes }]); }
    }
    Component {
        id: galleryComp
        Gallery {
            width: 1100
            height: 760
            toast: toastStub
            confirm: confirmStub
        }
    }
    Component {
        id: confirmComp
        ConfirmDialog {}
    }

    SignalSpy { id: editSpy; signalName: "editRequested" }

    // Only the players that come with the app.
    function init() {
        for (const s of Skins.listSkins().filter(s => !s.builtin))
            Skins.deleteSkin(s.id);
    }
    // A gallery whose players on screen have their pictures.
    function shelf(props) {
        const g = createTemporaryObject(galleryComp, tc, props || {});
        tryVerify(() => pictured(g), 10000);
        return g;
    }
    function cards(g) { // those that exist now
        const all = [];
        g.rows.forEach((r, i) => (r.items || []).forEach((it, n) => { const c = g.cardAt(i, n); if (c) all.push(c); }));
        return all;
    }
    function pictured(g) { const all = cards(g); return all.length > 0 && all.every(c => c.shelfRow.complete); }
    function everyone(g) { return [].concat(...g.rows.map(r => (r.items || []).map(it => it.id))); }
    function titles(g) { return g.rows.filter(r => r.title).map(r => r.title); }
    function findAll(item, test) { return [].concat(test(item) ? [item] : [], ...Array.from(item.children).map(c => findAll(c, test))); }

    function playerJson(name) {
        return JSON.stringify({ format: "necos-miniplayer-skin", version: 1, meta: { name: name }, canvas: { width: 200, height: 80 },
                                assets: {}, elements: [{ type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" } }] });
    }
    function has(id) { return Skins.listSkins().some(s => s.id === id); }

    // Where there is no trash (some disks; here, always: tests don't fill yours), it says so and
    // deletes for good only after asking again.
    function test_deleteWithoutATrash() {
        const id = Skins.saveSkin(playerJson("Unwanted"));
        const g = createTemporaryObject(galleryComp, tc);
        confirmStub.asked = [];
        g.removeSkin(id, "Unwanted");
        compare(confirmStub.asked.length, 1);
        compare(confirmStub.asked[0].yesText, "Move to trash");
        verify(has(id));
        confirmStub.asked[0].yes();
        compare(confirmStub.asked.length, 2);
        verify(confirmStub.asked[1].text.includes("couldn't be moved to the trash"));
        compare(confirmStub.asked[1].yesText, "Delete for good");
        verify(has(id)); // nothing is gone before the second yes
        confirmStub.asked[1].yes();
        verify(!has(id));
        compare(toastStub.last, "Deleted");
        verify(!toastStub.lastError);
    }

    // A yes can lead to the next question in the same dialog.
    function test_askingAgainFromAnAnswer() {
        const d = createTemporaryObject(confirmComp, tc);
        const answers = [];
        d.ask("First?", { yes: "Yes" }, () => {
            answers.push(1);
            d.ask("Second?", { yes: "Sure" }, () => answers.push(2));
        });
        tryVerify(() => d.opened);
        findButton(d, "Yes").clicked();
        tryVerify(() => d.opened && d.message === "Second?");
        findButton(d, "Sure").clicked();
        compare(answers, [1, 2]);
        tryVerify(() => !d.visible);
    }
    function findButton(d, text) { return findAll(d.contentItem || d, i => i.text === text && !!i.clicked)[0] || null; }

    // ---- who stands where ----

    // Yours first, when there are any, then a shelf per family; everyone once. What an earlier
    // version of the app left in your folder comes last.
    function test_shelves() {
        const g = createTemporaryObject(galleryComp, tc);
        const families = ["Everyday", "Hi-fi", "Paper and pictures", "Screens", "Lyrics", "Streaming"];
        compare(titles(g), families);
        const all = Skins.listSkins();
        compare(everyone(g).sort(), all.map(s => s.id).sort());
        let title = "";
        for (const r of g.rows) {
            title = r.title || title;
            for (const it of r.items || [])
                compare(families[Shelf.families.findIndex(f => f[0] === all.find(s => s.id === it.id).tags[0])], title, it.id);
        }
        const id = Skins.saveSkin(playerJson("Mine"));
        compare(titles(g), ["Yours"].concat(families));
        compare(g.rows[1].items.map(it => it.id), [id]);
        const signed = tags => {
            const player = JSON.parse(playerJson("Signed"));
            player.meta.author = "Neco's Miniplayer";
            player.meta.tags = tags;
            return Skins.saveSkin(JSON.stringify(player));
        };
        const old = signed(["retro", "lyrics"]);
        compare(titles(g), ["Yours"].concat(families, "From earlier versions"));
        compare(g.rows[g.rows.length - 1].items.map(it => it.id), [old]);
        const friends = signed(["hifi"]); // one of today's, exported and sent by somebody
        compare(g.rows[1].items.map(it => it.id).sort(), [id, friends].sort());
        Skins.deleteSkin(id);
        Skins.deleteSkin(friends);
        compare(titles(g), families.concat("From earlier versions"));
        Skins.deleteSkin(old);
        compare(titles(g), families);
    }

    function test_fullRows_data() {
        return [
            { tag: "two even rows", column: 1332, widths: [380, 388, 200, 300, 44, 260, 380], rows: [[0, 1, 2], [3, 4, 5, 6]] },
            { tag: "nobody alone at the end", column: 1332, widths: [400, 400, 400, 400], rows: [[0, 1], [2, 3]] },
            { tag: "unless there is no other way", column: 852, widths: [400, 400, 400], rows: [[0, 1], [2]] },
            { tag: "wider than the window", column: 300, widths: [100, 500, 100], rows: [[0, 2], [1]] },
            { tag: "the tall ones together", column: 1332, widths: [388, 336, 240, 352, 44, 300, 380], heights: [144, 52, 240, 162, 348, 184, 200],
              rows: [[0, 1, 3], [2, 4, 5, 6]] },
            { tag: "a short row comes last", column: 1000, widths: [480, 200, 480, 480, 480], heights: [99, 50, 99, 99, 99], rows: [[0, 2], [3, 4], [1]] },
            { tag: "unless the first one is in it", column: 1000, widths: [200, 200, 480, 480, 480, 480], heights: [50, 50, 99, 99, 99, 99], rows: [[0, 1], [2, 3], [4, 5]] },
            { tag: "nobody alone at the start", column: 852, widths: [300, 400, 400, 400, 400], heights: [50, 99, 99, 99, 99], rows: [[1, 2], [3, 4], [0]] },
            { tag: "even in a wide window too", column: 1872, widths: [388, 336, 240, 352, 44, 300, 380], heights: [144, 52, 240, 162, 348, 184, 200],
              rows: [[0, 1, 3], [2, 4, 5, 6]] },
            { tag: "one row where it fits", column: 2512, widths: [388, 336, 240, 352, 44, 300, 380], rows: [[0, 1, 2, 3, 4, 5, 6]] },
            { tag: "nobody", column: 300, widths: [], rows: [] },
        ];
    }
    function test_fullRows(data) {
        const items = data.widths.map((w, i) => ({ i: i, w: w, h: data.heights ? data.heights[i] : 100 }));
        compare(Shelf.fill(items, data.column, 40).map(r => r.map(it => it.i)), data.rows);
    }

    function test_roomNoLayerReaches_data() {
        const layer = more => Object.assign({ x: 100, y: 50, w: 60, h: 80 }, more);
        return [
            { tag: "its box", layers: [layer()], reach: Qt.rect(100, 50, 60, 80) },
            { tag: "all of them", layers: [layer(), layer({ x: 10 })], reach: Qt.rect(10, 50, 150, 80) },
            { tag: "but not a hidden one", layers: [layer(), layer({ x: 10, visible: false })], reach: Qt.rect(100, 50, 60, 80) },
            { tag: "turned, it may point any way", layers: [layer({ rotation: 30 })], reach: Qt.rect(80, 40, 100, 100) },
            { tag: "moving with the song", layers: [layer({ follow: { source: "position", x: -70, y: 20 } })], reach: Qt.rect(30, 50, 130, 100) },
            { tag: "moving with nothing", layers: [layer({ follow: { source: "none", x: -70, y: 20 } })], reach: Qt.rect(100, 50, 60, 80) },
            { tag: "never past the canvas", layers: [layer({ x: -500, w: 5000 })], reach: Qt.rect(0, 50, 400, 80) },
            { tag: "nothing at all", layers: [], reach: Qt.rect(0, 0, 400, 300) },
        ];
    }
    function test_roomNoLayerReaches(data) {
        const skin = JSON.parse(playerJson("Reach"));
        skin.canvas = { width: 400, height: 300 };
        skin.elements = data.layers.map(l => Object.assign({ type: "text", props: { text: "hi" } }, l));
        const id = Skins.saveSkin(JSON.stringify(skin));
        compare(Skins.listSkins().find(s => s.id === id).reach, data.reach);
    }

    // Two players of yours, one on a canvas much bigger than itself: both stand on the line, side
    // by side, as far from each other as all the others.
    function test_sideBySide() {
        const box = (color, x, y, w, h) => ({ type: "frame", x: x, y: y, w: w, h: h, props: { shape: "rounded", radius: 0, fillType: "solid", fill: color, strokeWidth: 0 } });
        const save = (name, canvas, layer) => Skins.saveSkin(JSON.stringify(Object.assign(JSON.parse(playerJson(name)), { canvas: canvas, elements: [layer] })));
        const big = save("Big canvas", { width: 537, height: 475 }, box("#ff336699", 30, 10, 368, 216));
        const small = save("Small", { width: 120, height: 60 }, box("#ff993333", 0, 0, 120, 60));
        const g = shelf();
        // The big one in front: its empty margin reaches into the smaller one's picture.
        g.skins = [big, small].map(id => g.skins.find(s => s.id === id));
        tryVerify(() => pictured(g), 10000);
        g.choose(cards(g)[0]);
        const found = {}, img = grabImage(g); // what one sees of each
        for (let y = 0; y < 500; ++y)
            for (let x = 0; x < 700; ++x) {
                const c = String(img.pixel(x, y));
                if (c !== "#336699" && c !== "#993333")
                    continue;
                const f = found[c] = found[c] || { left: x, right: x, top: y, foot: y };
                f.left = Math.min(f.left, x);
                f.right = Math.max(f.right, x);
                f.foot = y;
            }
        const a = found["#336699"], b = found["#993333"], all = cards(g), first = all[0].skinId === big ? a : b, second = first === a ? b : a;
        compare([a.right - a.left + 1, a.foot - a.top + 1], [368, 216]); // at its real size
        compare(b.right - b.left + 1, 120);
        compare(first.left, Theme.margin);
        compare(second.left - first.right - 1, g.gap);
        compare(a.foot, b.foot);
        compare(a.foot + 1, all[0].mapToItem(g, 0, all[0].line).y);
        verify([big, small].indexOf(all[1].skinId) >= 0);
    }

    // Under a thin player the name is whole and the marks go below it, until the buttons need the place.
    function test_marksOfAThinPlayer() {
        const used = Skins.activeSkinId;
        Skins.activeSkinId = "builtin:spine";
        const g = shelf({ width: 1380 }), card = cards(g).find(c => c.skinId === "builtin:spine");
        const text = t => findAll(card, i => i.text === t && i.truncated !== undefined)[0];
        const name = text("Spine"), mark = text("In use");
        verify(!name.truncated && mark.visible);
        verify(mark.mapToItem(card, 0, 0).y >= name.y + name.height);
        g.choose(card);
        verify(!mark.visible && findButton(card, "Customize").visible);
        Skins.activeSkinId = used;
    }

    // ---- searching ----
    function test_search() {
        const mine = Skins.saveSkin(playerJson("Café com Música"));
        const g = createTemporaryObject(galleryComp, tc);
        const before = everyone(g);
        g.search = " cafe COM musica";
        compare(everyone(g), [mine]);
        compare(titles(g), []); // what is found stands together
        g.search = "a"; // the order is the one of the shelves
        verify(everyone(g).length > 5);
        compare(everyone(g), before.filter(id => everyone(g).indexOf(id) >= 0));
        g.search = "hi-fi"; // a shelf by its name
        verify(everyone(g).indexOf("builtin:cassette") >= 0);
        g.search = "xyzzy";
        compare(g.found, 0);
        const all = findButton(g, "Show all players");
        verify(all.visible);
        all.clicked();
        compare(everyone(g), before);
        verify(!all.visible);
    }

    // ---- pictures, and the one that is alive ----
    function players(g) { return findAll(g, i => i.skin !== undefined && i.editMode !== undefined).length; }
    function maker(g) { return findAll(g, i => i.taken !== undefined && !!i.want)[0]; }

    function test_onlyOneIsAlive() {
        const g = shelf();
        tryVerify(() => pictured(g) && players(g) === 0, 10000); // none is needed once its picture is there
        const [a, b] = cards(g), some = cards(g).slice(0, 7); // (rows further down may come later)
        const where = () => some.map(c => [c.skinId, c.mapToItem(g, 0, 0), c.width, c.height].join());
        const before = where();
        g.choose(a);
        tryVerify(() => !!a.liveSkin, 10000);
        g.choose(b);
        tryVerify(() => !!b.liveSkin && !a.liveSkin && players(g) === 1, 10000);
        compare(where(), before); // and what you can do with it moved nothing
        verify(findButton(b, "Customize"));
        g.choose(null);
        tryVerify(() => players(g) === 0, 10000);
    }
    // Its buttons work on the floating player. Here the mouse is on the player, whatever part of it
    // is there: it stays alive, a click uses it, and the wheel turns the page.
    function test_mouseOnItsControls() {
        const skin = JSON.parse(playerJson("Remote"));
        skin.elements = [{ type: "frame", x: 0, y: 0, w: 200, h: 80, props: { color: "#336699" } },
                         { type: "button", x: 0, y: 0, w: 200, h: 40, props: { action: "playpause" } },
                         { type: "progress", x: 0, y: 40, w: 200, h: 40 }];
        const id = Skins.saveSkin(JSON.stringify(skin)), before = Skins.activeSkinId;
        const g = shelf(), card = cards(g).find(c => c.skinId === id), list = findAll(g, i => !!i.positionViewAtIndex)[0];
        let comes = 0;
        card.chosenChanged.connect(() => ++comes);
        for (const y of [20, 60]) { // the button, the bar
            const at = card.mapToItem(g, 100, card.line - 80 + y);
            comes = 0;
            mouseMove(g, at.x - 1, at.y);
            mouseMove(g, at.x, at.y);
            tryVerify(() => !!card.liveSkin, 10000);
            wait(500);
            verify(!!card.liveSkin);
            compare(comes, 1);
            compare(findAll(card, i => !!i.containsMouse).length, 0); // (nothing lights up that doesn't work)
            mouseClick(g, at.x, at.y);
            compare(Skins.activeSkinId, id);
            Skins.activeSkinId = before;
            findAll(g, i => i.placeholderText === "Search players…")[0].forceActiveFocus(); // (the click left the keyboard there)
            mouseMove(g, 1, 1);
            tryVerify(() => !card.liveSkin, 10000);
        }
        const bar = card.mapToItem(g, 100, card.line - 20);
        mouseMove(g, bar.x, bar.y);
        tryVerify(() => !!card.liveSkin, 10000);
        mouseWheel(g, bar.x, bar.y, 0, -120);
        tryVerify(() => list.contentY > list.originY + 20, 10000);
    }
    // Left alone with the mouse on it, it stops after a while, and moving the mouse wakes it up.
    function test_stopsUnderAStillMouse() {
        const g = shelf(), card = cards(g)[0], at = card.mapToItem(g, 60, card.line - 20);
        const awake = () => findAll(card, i => i.skin !== undefined && i.editMode !== undefined)[0].running;
        card.tiresAfter = 1500;
        mouseMove(g, at.x - 1, at.y);
        mouseMove(g, at.x, at.y);
        tryVerify(() => !!card.liveSkin && awake(), 10000);
        tryVerify(() => !awake(), 10000);
        mouseMove(g, at.x + 1, at.y);
        verify(awake());
    }
    // At 125 % some versions of Qt make a picture bigger than it was asked for: it is taken again.
    Component {
        id: paintedComp
        Rectangle {
            color: GraphicsInfo.api === GraphicsInfo.Software ? Theme.bg : "transparent" // as on the shelf
            width: 100
            height: 50
            Rectangle { x: 10; y: 5; width: 60; height: 30; color: "#336699" }
        }
    }
    function test_picturesFitTheScreen() {
        const item = createTemporaryObject(paintedComp, tc), size = Qt.size(100, 50), ratio = 1.3;
        const take = times => { // a Qt that makes them `times` bigger
            const asked = Skins.grabSize(size, ratio);
            let still = null; // (at once: Qt 6.8 throws the picture away after telling)
            verify(item.grabToImage(shot => still = Skins.keepStill("builtin:card", "test", size, ratio, shot),
                                    Qt.size(Math.round(asked.width * times), Math.round(asked.height * times))));
            tryVerify(() => !!still, 10000);
            return still;
        };
        compare(Skins.grabSize(size, ratio), Qt.size(130, 65));
        verify(take(ratio).again);
        compare(Skins.grabSize(size, ratio), Qt.size(100, 50));
        const still = take(ratio);
        verify(!!still.url && !still.again);
        compare([still.left, still.top, still.right, still.foot], item.color.a ? [0, 0, 0, 0] : [10, 5, 30, 15]);
    }
    // Taken once: the next time they are read from the disk. What you change gets a new one.
    function test_picturesAreKept() {
        const skin = JSON.parse(playerJson("Mine"));
        skin.id = Skins.saveSkin(JSON.stringify(skin));
        const first = shelf();
        tryVerify(() => cards(first).every(c => !!Skins.still(c.skinId, first.look, Qt.size(c.areaWidth, c.areaHeight), first.ratio).url), 10000);
        const g = shelf();
        compare(maker(g).taken, 0);
        const before = cards(g)[0].picture;
        skin.elements[0].props.text = "something else";
        compare(Skins.saveSkin(JSON.stringify(skin)), skin.id);
        tryVerify(() => maker(g).taken === 1 && pictured(g), 10000);
        compare(cards(g)[0].skinId, skin.id);
        verify(cards(g)[0].picture !== before);
    }

    // A queued card still describes the old file until the directory watcher catches up.
    function test_replacedBeforePicture() {
        const id = Skins.saveSkin(playerJson("Queued"));
        const g = createTemporaryObject(galleryComp, tc, { search: "Queued", onScreen: false });
        const m = maker(g);
        tryVerify(() => m.waiting.length > 0);
        verify(TestFiles.write(Skins.skinsFolder + "/" + id + ".neco", playerJson("Replacement")));
        g.onScreen = true;
        tryVerify(() => pictured(g) || !g.found, 10000);
        compare(m.taken, 0);
    }

    // A sync tool replaces the file after the player was loaded, before its picture is kept.
    function test_replacedDuringPicture() {
        const id = Skins.saveSkin(playerJson("Changing"));
        const g = createTemporaryObject(galleryComp, tc, { search: "Changing" }), m = maker(g);
        let replaced = false;
        m.playerChanged.connect(() => {
            if (m.player && !replaced)
                replaced = TestFiles.write(Skins.skinsFolder + "/" + id + ".neco", playerJson("Changing again"));
        });
        tryVerify(() => replaced && pictured(g), 10000);
        tryVerify(() => cards(g)[0]?.name === "Changing again" && pictured(g), 10000);
        compare(m.taken, 2);
    }

    // On a screen with another scale, others are taken: these would be blurred there.
    function test_picturesOfAnotherScreen() {
        const g = shelf(), before = cards(g).map(c => String(c.picture));
        const original = g.ratio;
        g.ratio = original === 2 ? 1 : 2;
        tryVerify(() => pictured(g) && cards(g).every((c, i) => String(c.picture) !== before[i]), 10000);
        g.ratio = original;
        tryVerify(() => pictured(g), 10000);
    }

    // ---- by the keyboard ----
    function test_keyboard() {
        const g = shelf(), all = everyone(g), rows = g.rows.filter(r => r.items).map(r => r.items.map(it => it.id));
        const at = () => g.focused && g.focused.activeFocus ? g.focused.skinId : "";
        tc.Window.window.requestActivate();
        tryVerify(() => tc.Window.active, 10000);
        g.goToId("");
        for (const id of all) { // everyone, in order
            compare(at(), id);
            keyClick(Qt.Key_Right);
        }
        compare(at(), all[all.length - 1]); // nothing after the last one
        keyClick(Qt.Key_Home);
        compare(at(), all[0]);
        keyClick(Qt.Key_Left);
        compare(at(), all[0]);
        keyClick(Qt.Key_Down);
        verify(rows[1].indexOf(at()) >= 0);
        keyClick(Qt.Key_Up);
        verify(rows[0].indexOf(at()) >= 0);
        keyClick(Qt.Key_End);
        compare(at(), all[all.length - 1]);

        // Space edits it, Enter uses it.
        const used = Skins.activeSkinId, shown = Floating.shown;
        keyClick(Qt.Key_Home);
        keyClick(Qt.Key_Right);
        editSpy.clear();
        editSpy.target = g;
        keyClick(Qt.Key_Space);
        compare(editSpy.count, 1);
        compare(editSpy.signalArguments[0][0], all[1]);
        keyClick(Qt.Key_Return);
        compare(Skins.activeSkinId, all[1]);
        compare(at(), all[1]);

        // Tab: its buttons (Use is gone: it is in use), then what comes after the shelf. And back.
        const card = g.focused, folder = findButton(g, "Open folder");
        for (let i = 0; i < 3; ++i) {
            keyClick(Qt.Key_Tab);
            verify(card.focusInside && !card.activeFocus, i);
        }
        keyClick(Qt.Key_Tab);
        verify(folder.activeFocus);
        keyClick(Qt.Key_Backtab);
        compare(at(), all[1]);
        Skins.activeSkinId = used;
        Floating.shown = shown;
    }

    function test_actionsInASnapshot() {
        const g = shelf();
        g.showActionsOf = "builtin:card";
        compare(g.chosen.skinId, "builtin:card");
        const other = shelf({ showActionsOf: "builtin:card" });
        compare(other.chosen.skinId, "builtin:card");
    }

    function test_surfaceIsRemembered() {
        const first = galleryComp.createObject(tc);
        verify(!first.light);
        first.light = true;
        first.destroy();
        wait(0);
        const g = createTemporaryObject(galleryComp, tc);
        verify(g.light);
        g.light = false;
    }
}
