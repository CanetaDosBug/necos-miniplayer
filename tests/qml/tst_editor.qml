import QtQuick
import QtTest
import Necos

// The real editor: opens, edits, undoes, redoes, saves, applies, and answers the keyboard.
TestCase {
    id: tc
    name: "Editor"
    width: 1200
    height: 800
    when: windowShown

    QtObject {
        id: toastStub
        property string last
        property bool lastError
        function show(msg, err) { last = msg; lastError = !!err; }
    }
    QtObject {
        id: confirmStub
        property string last
        function ask(msg, opts, yes, no) { last = msg; if (yes) yes(); }
    }
    Component {
        id: editorComp
        EditorPage {
            width: 1200
            height: 800
            toast: toastStub
            confirm: confirmStub
        }
    }

    function makeEditor() {
        const ed = createTemporaryObject(editorComp, tc);
        verify(ed);
        ed.openSkin("builtin:card");
        verify(ed.skin);
        compare(ed.dirty, false);
        return ed;
    }

    // The stage asks for the song's lyrics only while it shows a lyrics element.
    function test_stageShowsLyrics() {
        const ed = makeEditor();
        verify(!ed.showsLyrics);
        ed.openSkin("builtin:lyric-sheet");
        verify(ed.showsLyrics);
        ed.active = false; // another page is open
        verify(!ed.showsLyrics);
    }

    // Layers that swap places under the mouse are not drawn on top of each other: the stage shows
    // one moment at a time, and always the layer being edited.
    function test_stageShowsOneMoment() {
        const ed = makeEditor();
        const stage = findChild(ed, "stageRenderer"), button = findChild(ed, "mouseOverButton");
        const at = (show) => ed.skin.elements.findIndex(e => e.show === show && e.type === "text");
        const away = at("nothover"), over = at("hover");
        verify(away >= 0 && over >= 0 && ed.mouseMatters);
        verify(stage.hostAt(away).shownNow && !stage.hostAt(over).shownNow);
        const e = ed.skin.elements[over];
        verify(ed.hitTest(e.x + e.w / 2, e.y + e.h / 2) !== over); // what can't be seen can't be clicked
        ed.sel = over;
        verify(stage.hostAt(over).shownNow);
        ed.sel = -1;
        button.click();
        verify(!stage.hostAt(away).shownNow && stage.hostAt(over).shownNow);
        button.click();
        verify(stage.hostAt(away).shownNow && !stage.hostAt(over).shownNow);
        button.click();
        ed.openSkin("builtin:dusk");
        verify(!ed.mouseOver);
        ed.startFrom("");
        verify(!ed.mouseMatters);
    }

    function test_addMutateUndoRedo() {
        const ed = makeEditor();
        const n = ed.skin.elements.length;
        ed.addElement("text");
        compare(ed.skin.elements.length, n + 1);
        compare(ed.sel, n);
        verify(ed.dirty);
        compare(ed.selEl.type, "text");

        ed.lastTag = "";
        ed.mutate(e => e.props.text = "Hello {artist}", "p.text");
        compare(ed.selEl.props.text, "Hello {artist}");
        verify(ed.canUndo);
        ed.undo();
        compare(ed.selEl.props.text, "{title}");
        verify(ed.canRedo);
        ed.redo();
        compare(ed.selEl.props.text, "Hello {artist}");
        ed.undo(); ed.undo();
        compare(ed.skin.elements.length, n);
    }

    function test_fiftyLayerEdits() {
        const ed = makeEditor();
        ed.startFrom("");
        const n = ed.skin.elements.length;
        for (let i = 0; i < 50; ++i) ed.addElement("text");
        for (let i = 49; i >= 0; --i) {
            ed.undo();
            compare(ed.skin.elements.length, n + i);
        }
        for (let i = 1; i <= 50; ++i) {
            ed.redo();
            compare(ed.skin.elements.length, n + i);
        }
    }

    function test_saveEndsAnUndoStep() {
        const ed = makeEditor();
        ed.setMeta("name", "Saved");
        const id = ed.save();
        verify(id);
        ed.setMeta("name", "Unsaved");
        ed.undo();
        Skins.deleteSkin(id);
        compare(ed.skin.meta.name, "Saved");
    }

    function test_editsAreGroupedWhileDragging() {
        const ed = makeEditor();
        ed.sel = 0;
        const x0 = ed.selEl.x;
        for (let i = 1; i <= 10; ++i)
            ed.mutate(e => e.x = x0 + i, "drag");
        compare(ed.selEl.x, x0 + 10);
        ed.undo(); // a single step undoes the whole drag
        compare(ed.selEl.x, x0);
    }

    function test_layersOrderDuplicateRemove() {
        const ed = makeEditor();
        const n = ed.skin.elements.length;
        ed.sel = 0;
        const name0 = ed.skin.elements[0].name;
        ed.moveLayer(1);
        compare(ed.sel, 1);
        compare(ed.skin.elements[1].name, name0);
        ed.moveLayer(-1);
        compare(ed.skin.elements[0].name, name0);
        ed.moveLayer(-1); // already at the back: nothing happens
        compare(ed.sel, 0);

        ed.duplicateSelected();
        compare(ed.skin.elements.length, n + 1);
        compare(ed.skin.elements[1].x, ed.skin.elements[0].x + 10);
        ed.removeSelected();
        compare(ed.skin.elements.length, n);
    }

    function test_alignCopyPasteNudge() {
        const ed = makeEditor();
        ed.addElement("button");
        ed.align("hcenter");
        compare(ed.selEl.x, Math.round((ed.skin.canvas.width - ed.selEl.w) / 2));
        ed.align("bottom");
        compare(ed.selEl.y, ed.skin.canvas.height - ed.selEl.h);
        ed.align("left");
        compare(ed.selEl.x, 0);
        ed.nudge(5, -3);
        compare(ed.selEl.x, 5);
        const n = ed.skin.elements.length;
        ed.copySelected();
        ed.paste();
        compare(ed.skin.elements.length, n + 1);
        compare(ed.selEl.x, 17);
    }

    // A name longer than a player file can hold gets a shorter one right away, and never the same
    // one for two pictures: after saving, every layer still finds its own.
    function test_longPictureNames() {
        const red = "data:image/png;base64,UkVE", blue = "data:image/png;base64,QkxVRQ==";
        const ed = makeEditor();
        ed.startFrom("");
        const lengthy = "a holiday picture ".repeat(12), a = ed.storeAsset(lengthy + "1.png", red), b = ed.storeAsset(lengthy + "2.png", blue);
        verify(a !== b && a.length <= 120 && b.length <= 120);
        verify(a.endsWith(".png") && b.endsWith(".png"));
        compare(ed.storeAsset(lengthy + "1.png", red), a);
        for (const name of [a, b]) {
            ed.addElement("sticker");
            ed.mutate(e => e.props.src = "asset:" + name, "p.src");
        }
        const id = Skins.saveSkin(JSON.stringify(ed.skin)), saved = JSON.parse(Skins.loadSkin(id));
        const data = saved.elements.filter(e => e.type === "sticker").map(e => saved.assets[e.props.src.slice(6)]);
        compare(data, [red, blue]);
        Skins.deleteSkin(id);
    }

    // The sound and the volume are read only while the stage shows something that uses them.
    function test_stageShowsSoundAndVolume() {
        const ed = makeEditor();
        ed.startFrom("");
        const simulated = Audio.simulate;
        Audio.simulate = true; // the stage dances to the sample song
        verify(!ed.showsAudio && !ed.showsVolume);
        ed.addElement("visualizer");
        verify(ed.showsAudio && !ed.showsVolume);
        ed.addElement("volume");
        verify(ed.showsVolume);
        ed.active = false;
        verify(!ed.showsAudio && !ed.showsVolume);
        Audio.simulate = simulated;
    }

    function test_pasteKeepsBothPicturesWithTheSameName() {
        const ed = makeEditor();
        ed.startFrom("builtin:vu");
        const panel = ed.skin.assets.front;
        ed.sel = ed.skin.elements.findIndex(e => e.props.src === "asset:front");
        verify(ed.sel >= 0);
        ed.copySelected();
        ed.startFrom("builtin:deck");
        const original = ed.skin.assets.front;
        verify(!!original && !!panel && original !== panel);
        ed.paste();
        const pasted = ed.selEl.props.src.slice(6);
        compare(ed.fileCopy().assets[pasted], panel);
        compare(ed.fileCopy().assets.front, original);
        ed.undo();
        compare(ed.fileCopy().assets.front, original);
        verify(ed.fileCopy().assets[pasted] === undefined);
    }

    function test_hitTestRespectsLockAndVisibility() {
        const ed = makeEditor();
        ed.startFrom("");
        ed.addElement("button");
        const b = ed.selEl;
        const cx = b.x + b.w / 2, cy = b.y + b.h / 2;
        compare(ed.hitTest(cx, cy), 1);
        ed.mutate(e => e.locked = true, "lock");
        compare(ed.hitTest(cx, cy), 0); // locked: the click falls through to the background
        ed.mutate(e => e.locked = false, "lock");
        ed.mutate(e => e.visible = false, "visible");
        compare(ed.hitTest(cx, cy), 0);
        compare(ed.hitTest(-50, -50), -1);
    }

    // What the song has moved, or is turned, is clicked, framed and resized where it is drawn.
    function test_followedElementIsWhereItIsDrawn() {
        const win = createTemporaryObject(windowComp, tc, { initialPage: "editor" });
        win.show();
        win.requestActivate();
        tryVerify(() => win.active, 10000);
        const ed = win.editor;
        tryVerify(() => !!ed.skin, 10000);
        ed.startFrom("");
        ed.addElement("button");
        // Standing on its side, 100 px to the right of where it was put.
        ed.mutate(e => { e.x = 40; e.y = 40; e.w = 40; e.h = 20; e.rotation = 90; e.follow = { source: "position", x: 100, from: 0, to: 0 }; }, "f");
        const box = findChild(ed, "selBox"), h = box.host;
        tryCompare(h, "followT", 1, 10000);
        compare(ed.hitTest(160, 33), 1);
        compare(ed.hitTest(160, 67), 1);
        compare(ed.hitTest(145, 50), 0); // beside it
        compare(ed.hitTest(60, 50), 0);  // where it was put
        compare(box.rotation, 90);
        const mid = box.mapToItem(box.parent, box.width / 2, box.height / 2);
        fuzzyCompare(mid.x, 160 * ed.zoom, 0.01);
        fuzzyCompare(mid.y, 50 * ed.zoom, 0.01);
        fuzzyCompare(box.width, 40 * ed.zoom + 2, 0.01);

        // Pulling a corner stretches it along its own side, and the corner across stays.
        const handle = descendants(box, i => i.hx === 1 && i.hy === 1, [])[0];
        // (the window lays itself out and fits the player to it first)
        let last = null;
        tryVerify(() => {
            const p = handle.mapToItem(ed, 5, 5), same = !!last && p.x === last.x && p.y === last.y && p.y > 100;
            last = p;
            return same;
        }, 10000);
        const across = h.mapToItem(h.parent, 0, 0);
        const from = handle.mapToItem(ed, 5, 5);
        mousePress(ed, from.x, from.y);
        mouseMove(ed, from.x, from.y + 10 * ed.zoom, -1, Qt.LeftButton);
        mouseMove(ed, from.x, from.y + 20 * ed.zoom, -1, Qt.LeftButton);
        mouseRelease(ed, from.x, from.y + 20 * ed.zoom);
        fuzzyCompare(ed.selEl.w, 60, 1);
        fuzzyCompare(ed.selEl.h, 20, 1);
        const after = h.mapToItem(h.parent, 0, 0);
        fuzzyCompare(after.x, across.x, 1);
        fuzzyCompare(after.y, across.y, 1);

        // A zero-size layer has no inverse transform and cannot be resized by dragging.
        ed.mutate(e => e.follow = { source: "position", size: 0, from: 0, to: 0 }, "zero");
        tryCompare(box, "k", 0);
        verify(!handle.visible);
        compare(ed.hitTest(10, 10), 0);

        // Once it has faded out, a click goes to what is behind it.
        ed.mutate(e => e.follow = { source: "position", opacity: -1, from: 0, to: 0 }, "f2");
        tryVerify(() => h.gone, 10000);
        compare(ed.hitTest(60, 50), 0);
    }

    function test_canvasClamp() {
        const ed = makeEditor();
        ed.setCanvas(5, 99999);
        compare(ed.skin.canvas.width, 40);
        compare(ed.skin.canvas.height, 2000);
    }

    // What the panels change shows on the stage at once (no need to reopen the player).
    function test_stageFollowsCanvasAndWindowEdits() {
        const ed = makeEditor();
        const r = findChild(ed, "stageRenderer");
        verify(r);
        const before = r.width;
        ed.setCanvas(300, 120);
        compare(r.width, 300);
        compare(r.height, 120);
        ed.setWindow("songChange", "glitch");
        compare(r.songEffect, "glitch");
        ed.setWindow("clickEffect", "hearts");
        compare(r.clickEffect, "hearts");
        ed.undo();
        compare(r.clickEffect === "hearts", false);
        ed.undo();
        ed.undo();
        compare(r.width, before);
    }

    function test_saveBuiltinMakesCopyAndApply() {
        const ed = makeEditor();
        ed.setMeta("name", "My Test Cloud");
        const id = ed.save();
        verify(id.length > 0);
        verify(!Skins.isBuiltin(id));
        verify(Skins.exists(id));
        compare(ed.dirty, false);
        verify(Skins.exists("builtin:card"));
        ed.mutate(e => e.x += 1, "x", 0);
        ed.apply();
        compare(Skins.activeSkinId, id);
        compare(Skins.loadSkin(id).indexOf("My Test Cloud") >= 0, true);
        verify(Skins.deleteSkin(id));
    }

    function test_guardAsksBeforeDiscarding() {
        const ed = makeEditor();
        ed.mutate(e => e.x += 1, "x", 0);
        verify(ed.dirty);
        confirmStub.last = "";
        let ran = false;
        ed.guard(() => ran = true);
        verify(confirmStub.last.length > 0);
        verify(ran);
        verify(Skins.deleteSkin(ed.skin.id));
    }

    function test_blankAndPrune() {
        const ed = makeEditor();
        ed.startFrom("");
        compare(ed.skin.elements.length, 1);
        ed.skin.assets["leftover.png"] = "data:image/png;base64,AAAA";
        ed.skin.assets["used.png"] = "data:image/png;base64,BBBB";
        ed.addElement("sticker");
        ed.mutate(e => e.props.src = "asset:used.png", "src");
        const file = ed.fileCopy();
        verify(file.assets["used.png"] !== undefined);
        verify(file.assets["leftover.png"] === undefined);
        verify(ed.skin.assets["leftover.png"] !== undefined); // the editor keeps it (undo may need it)
    }

    // A new "Image or GIF" waits for its image: one is chosen for it, or dropped onto it.
    function test_newImageWaitsForItsPicture() {
        const win = createTemporaryObject(windowComp, tc, { initialPage: "editor" });
        win.show();
        const ed = win.editor;
        ed.startFrom("");
        ed.addElement("sticker");
        compare(ed.selEl.props.src, "");
        const id = Skins.saveSkin(JSON.stringify(ed.skin)); // (it may wait for it until another day)
        compare(JSON.parse(Skins.loadSkin(id)).elements[1].props.src, "");
        compare(JSON.parse(Skins.loadSkin(id)).elements[1].fx.glowColor, ed.selEl.fx.glowColor);
        Skins.deleteSkin(id);
        const choose = findChild(ed, "chooseImage");
        verify(choose.visible);
        ed.sel = 0;
        verify(!choose.visible); // (the background waits for nothing)
        ed.sel = 1;
        ed.pendingField = { t: "image", k: "src" };
        ed.applyPicked(Qt.resolvedUrl("../data/pixel-heart.gif"));
        compare(ed.skin.elements.length, 2);
        compare(ed.selEl.props.src, "asset:pixel-heart.gif");
        verify(ed.selEl.props.pixelated);
        verify(!choose.visible && !ed.withoutImage(1));
        ed.undo();
        verify(ed.withoutImage(1));
        ed.dirty = false;
    }

    // Undo after saving brings back a deleted picture with its image: saving leaves unused assets
    // out of the file, never out of the editor.
    function test_undoAfterSaveKeepsAssets() {
        const ed = makeEditor();
        ed.startFrom("");
        const png = "data:image/png;base64,iVBORw0KGgo=";
        ed.skin.assets["kitty.png"] = png;
        ed.addElement("sticker");
        ed.mutate(e => e.props.src = "asset:kitty.png", "src");
        const id = ed.save();
        verify(id.length > 0);
        verify(Skins.loadSkin(id).indexOf("kitty.png") >= 0);
        ed.removeSelected();
        compare(ed.save(), id);
        compare(JSON.parse(Skins.loadSkin(id)).assets["kitty.png"], undefined); // unused: not in the file
        ed.undo();
        const back = ed.skin.elements[ed.skin.elements.length - 1];
        compare(back.props.src, "asset:kitty.png");
        compare(ed.skin.assets["kitty.png"], png);
        compare(ed.save(), id);
        compare(JSON.parse(Skins.loadSkin(id)).assets["kitty.png"], png);
        verify(Skins.deleteSkin(id));
    }

    function test_htmlElementWarnsAboutMemory() {
        const ed = makeEditor();
        toastStub.last = "";
        ed.addElement("html");
        verify(toastStub.last.indexOf("Chromium") >= 0);
    }

    function test_cutHideLockAndCycle() {
        const ed = makeEditor();
        const n = ed.skin.elements.length;
        ed.sel = 2;
        ed.toggleVisible();
        compare(ed.selEl.visible, false);
        ed.toggleVisible();
        compare(ed.selEl.visible, true);
        ed.toggleLock();
        verify(ed.selEl.locked);
        const x = ed.selEl.x;
        ed.nudge(5, 0);
        compare(ed.selEl.x, x); // locked elements don't move
        ed.toggleLock();
        ed.cutSelected();
        compare(ed.skin.elements.length, n - 1);
        ed.paste();
        compare(ed.skin.elements.length, n);
        ed.sel = n - 1;
        ed.selectNext(1);
        compare(ed.sel, 0);
        ed.selectNext(-1);
        compare(ed.sel, n - 1);
        ed.moveLayerToEnd(false);
        compare(ed.sel, 0);
    }

    // The real window, real key presses: Del deletes, arrows move, typing in a field is left alone.
    Component {
        id: windowComp
        AppWindow {}
    }
    // Minimized, the window needs nothing: no sound, no volume, no song going on on the stage.
    function test_minimizedWindowRests() {
        const win = createTemporaryObject(windowComp, tc, { initialPage: "editor" });
        win.show();
        const ed = win.editor;
        tryVerify(() => !!ed.skin && win.onScreen, 10000);
        ed.startFrom("");
        const simulated = Audio.simulate;
        Audio.simulate = true;
        ed.addElement("visualizer");
        ed.addElement("volume");
        const stage = findChild(ed, "stageRenderer");
        verify(win.showsAudio && win.showsVolume && stage.running && !stage.now.frozen);
        win.showMinimized();
        tryVerify(() => !win.onScreen, 10000);
        verify(!win.showsAudio && !win.showsVolume && !stage.running && stage.now.frozen);
        win.showNormal();
        tryVerify(() => win.showsAudio && stage.running && !stage.now.frozen, 10000);
        Audio.simulate = simulated;
    }

    Component {
        id: watchedComp
        Window {
            id: watched
            property alias exposed: watch.exposed
            width: 60
            height: 40
            WindowWatch { id: watch; window: watched }
        }
    }
    // (Wayland never says that a window is minimized, only that nothing of it can be seen.)
    function test_windowWatch() {
        const w = createTemporaryObject(watchedComp, tc);
        verify(!w.exposed);
        w.show();
        tryVerify(() => w.exposed, 10000);
        w.hide();
        tryVerify(() => !w.exposed, 10000);
    }

    // Liked songs → "Add a ♥ button to my player": a selected like button, inside the canvas.
    function test_addLikeButton() {
        const ed = makeEditor();
        const n = ed.skin.elements.length;
        ed.addLikeButton();
        compare(ed.skin.elements.length, n + 1);
        const b = ed.selEl;
        compare(b.type, "button");
        compare(b.props.action, "like");
        verify(b.x >= 0 && b.y >= 0 && b.x + b.w <= ed.skin.canvas.width && b.y + b.h <= ed.skin.canvas.height);
        verify(ed.dirty);
        ed.undo();
        compare(ed.skin.elements.length, n);
    }

    function descendants(item, pred, out) {
        if (pred(item))
            out.push(item);
        for (const c of item.children)
            descendants(c, pred, out);
        return out;
    }
    // Portuguese is longer: no line may widen the properties panel past its edge, and the
    // Inspector's own lists are translated. Tab leaves the description, Enter opens a list.
    function test_propertiesPanelInPortuguese() {
        Lang.language = "pt_BR";
        const win = createTemporaryObject(windowComp, tc, { initialPage: "editor" });
        win.show();
        win.requestActivate();
        tryVerify(() => win.active, 10000);
        const ed = win.editor;
        ed.openSkin("builtin:cassette"); // (has a stored picture: the longest line)
        const panel = descendants(ed, i => i.hasOwnProperty("labelWidth") && i.hasOwnProperty("fieldGroups"), [])[0];
        verify(panel);
        const shown = () => descendants(panel, i => i.visible && i.width > 0 && i.text !== undefined, []);
        tryVerify(() => shown().every(i => i.mapToItem(panel, i.width, 0).x <= panel.width), 10000,
                  "something is wider than the panel");
        const combos = descendants(panel, i => i.visible && i.displayText !== undefined && i.popup !== undefined, []);
        verify(combos.length > 0);
        compare(combos[0].displayText, "Mostrar com clique duplo (recomendado)");

        combos[0].forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Return);
        tryVerify(() => combos[0].popup.visible, 10000);
        keyClick(Qt.Key_Escape);
        tryVerify(() => !combos[0].popup.visible, 10000);

        const description = descendants(panel, i => i.cursorPosition !== undefined && i.wrapMode !== undefined
                                                    && i.Accessible.name === "Descrição", [])[0];
        description.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Tab);
        tryVerify(() => !description.activeFocus, 10000);
        verify(description.text.indexOf("\t") < 0);
        Lang.language = "en";
        ed.dirty = false;
        win.close();
    }

    function test_quitWithUnsavedWork() {
        const win = createTemporaryObject(windowComp, tc, { initialPage: "editor" });
        win.show();
        win.editor.startFrom("");
        verify(!win.editor.dirty, "nobody touched it: nothing to save");
        win.editor.addElement("text");
        win.allShortcuts.find(s => s.keys.includes("Ctrl+Q")).run();
        tryVerify(() => win.editor.confirm.opened, 10000);
        verify(win.editor.dirty);
        win.editor.confirm.close();
        win.editor.dirty = false;
        win.close();
    }

    function test_keyboardShortcuts() {
        const win = createTemporaryObject(windowComp, tc, { initialPage: "editor" });
        verify(win);
        win.show();
        win.requestActivate();
        tryVerify(() => win.active, 10000);
        const ed = win.editor;
        tryVerify(() => !!ed.skin, 10000);
        const n = ed.skin.elements.length;

        ed.sel = 1;
        ed.takeFocus();
        tryVerify(() => ed.keyFocus, 10000); // window activation settles asynchronously
        keyClick(Qt.Key_Delete);
        compare(ed.skin.elements.length, n - 1, "Del deletes the selected element");
        keyClick(Qt.Key_Z, Qt.ControlModifier);
        compare(ed.skin.elements.length, n, "Ctrl+Z brings it back");

        ed.sel = 1;
        ed.takeFocus();
        const x = ed.selEl.x, y = ed.selEl.y;
        keyClick(Qt.Key_Right);
        keyClick(Qt.Key_Down, Qt.ShiftModifier);
        compare(ed.selEl.x, x + 1);
        compare(ed.selEl.y, y + 10);

        keyClick(Qt.Key_Escape);
        compare(ed.sel, -1);
        keyClick(Qt.Key_Tab);
        compare(ed.sel, 0, "Tab selects the first element");

        // While typing in a text field, Del and Backspace edit the text, not the player.
        ed.sel = 1;
        const field = findChild(win.contentItem, "layerNameField");
        verify(field);
        field.forceActiveFocus();
        tryVerify(() => win.typing, 10000);
        keyClick(Qt.Key_Backspace);
        keyClick(Qt.Key_Delete);
        compare(ed.skin.elements.length, n);

        ed.takeFocus();
        tryVerify(() => ed.keyFocus, 10000);
        keyClick(Qt.Key_F1);
        tryVerify(() => win.shortcutsOpen, 10000);
        keyClick(Qt.Key_Escape);
        tryVerify(() => !win.shortcutsOpen, 10000);
        ed.dirty = false;
        win.close();
    }
}
