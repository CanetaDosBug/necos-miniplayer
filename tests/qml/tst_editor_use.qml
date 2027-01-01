import QtQuick
import QtTest
import Necos

// The editor and its fields as a person uses them: the preview on and off, half a code typed and
// left, everything undone.
TestCase {
    id: tc
    name: "EditorUse"
    width: 800
    height: 600
    when: windowShown

    QtObject { // (Main.qml, as far as the window knows it)
        id: app
        property bool snapshotMode: false
        property var previewSkin: null
        property int previewRev: 0
    }
    Component { id: windowComp; AppWindow { host: app; initialPage: "editor" } }
    Component { id: colorComp; ColorField { width: 200; value: "#ff00ff88" } }
    Component { id: nightComp; AutoSwitchEditor { width: 500 } }
    Component {
        id: weightComp
        FieldRow { width: 300; field: ({ k: "weight", l: "Weight", t: "enum", opts: [["400", "Regular"], ["600", "Semibold"]] }) }
    }

    function init() {
        for (const s of Skins.listSkins().filter(s => !s.builtin))
            Skins.deleteSkin(s.id);
        tc.Window.window.requestActivate();
    }
    function all(item, pick, out = []) {
        if (pick(item))
            out.push(item);
        for (const c of item.children)
            all(c, pick, out);
        return out;
    }
    function openEditor() {
        const win = createTemporaryObject(windowComp, tc);
        win.show();
        win.requestActivate();
        tryVerify(() => win.active && !!win.editor.skin, 10000);
        return win;
    }
    function typeOver(box, text) {
        box.forceActiveFocus();
        tryVerify(() => box.activeFocus, 10000);
        box.selectAll();
        for (const c of text)
            keyClick(c);
        compare(box.text, text);
    }

    // Off is off: the player on screen is the one in use again.
    function test_previewOnAndOff() {
        const win = openEditor(), ed = win.editor;
        ed.livePreview = true;
        verify(app.previewSkin === ed.skin);
        ed.sel = 0;
        ed.mutate(e => e.x += 5, "x");
        ed.save();
        ed.mutate(e => e.x += 5, "x");
        ed.livePreview = false;
        verify(app.previewSkin === null);
        ed.dirty = false;
        win.close();
    }

    // Enter in a field gives the keyboard back to the stage: the arrows move the element again.
    function test_enterLeavesAField() {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("");
        ed.addElement("text");
        ed.mutate(e => e.props.text = "Hello", "t");
        const box = all(win.contentItem, i => i.cursorPosition !== undefined && i.text === "Hello")[0];
        verify(box);
        box.forceActiveFocus();
        tryVerify(() => box.activeFocus, 10000);
        keyClick(Qt.Key_Return);
        tryVerify(() => ed.keyFocus, 10000);
        const x = ed.selEl.x;
        keyClick(Qt.Key_Right);
        compare(ed.selEl.x, x + 1);
        ed.dirty = false;
        win.close();
    }

    function test_everythingUndone() {
        const win = openEditor(), ed = win.editor;
        ed.addElement("text");
        verify(ed.dirty);
        ed.undo();
        verify(!ed.dirty, "as it was: nothing to save");
        ed.redo();
        verify(ed.dirty);
        ed.save();
        ed.undo();
        verify(ed.dirty, "the file has the text");
        ed.redo();
        verify(!ed.dirty);
        win.close();
    }

    function test_backToTheOriginalName() {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("builtin:card");
        const name = ed.skin.meta.name;
        ed.setMeta("name", "New name");
        verify(ed.dirty);
        ed.setMeta("name", name);
        verify(!ed.dirty);
        win.close();
    }

    function test_colorStillBeingEdited_data() {
        return ["save", "close", "quit", "another"].map(tag => ({ tag: tag, action: tag }));
    }
    function test_colorStillBeingEdited(data) {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("");
        ed.sel = 0;
        const box = all(win.contentItem, i => i.visible && i.cursorPosition !== undefined && i.text === "auto:dark")[0];
        verify(box);
        typeOver(box, "#112233");
        if (data.action === "save") {
            keyClick(Qt.Key_S, Qt.ControlModifier);
            compare(JSON.parse(Skins.loadSkin(ed.skin.id)).elements[0].props.fill, "#112233");
            verify(box.activeFocus); // on with the typing: Backspace removes a letter, not the layer
            const layers = ed.skin.elements.length;
            keyClick(Qt.Key_Backspace);
            compare(box.text, "#11223");
            compare(ed.skin.elements.length, layers);
        } else {
            if (data.action === "close")
                win.close();
            else if (data.action === "quit")
                win.requestQuit();
            else
                win.editSkin("builtin:deck");
            tryVerify(() => ed.confirm.opened, 3000);
            compare(ed.selEl.props.fill, "#112233");
            ed.confirm.close();
            ed.dirty = false;
        }
        win.close();
    }

    // A row of the layer's own settings is the same one from edit to edit: the slider stays in the
    // hand, all the way. (Qt 6.8 used to build the rows again at every step.)
    function test_draggedSliderKeepsUp() {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("builtin:card");
        ed.sel = ed.skin.elements.findIndex(e => e.type === "text");
        const spacing = all(win.contentItem, i => i.visible && i.handle && i.from === -2 && i.to === 16)[0];
        verify(spacing);
        let view = spacing;
        while (view.contentY === undefined)
            view = view.parent;
        waitForRendering(win.contentItem);
        view.contentY = spacing.mapToItem(view.contentItem, 0, 0).y - 100;
        compare(spacing.mapToItem(view, 0, 0).y, 100);
        const y = spacing.height / 2, x = spacing.handle.x + spacing.handle.width / 2;
        mousePress(spacing, x, y);
        for (const far of [0.3, 0.5, 0.7, 0.9]) {
            mouseMove(spacing, spacing.width * far, y, -1, Qt.LeftButton);
            verify(spacing.pressed, "still in the hand at " + far);
            compare(ed.selEl.props.spacing, spacing.value);
        }
        mouseRelease(spacing, spacing.width * 0.9, y);
        verify(ed.selEl.props.spacing > 12, "ends at " + ed.selEl.props.spacing);
        ed.dirty = false;
        win.close();
    }

    // The picker of a color: the player shows what is chosen while it is being chosen, one drag is one
    // step to undo, and the keys belong to the picker (Del doesn't take the layer away).
    function test_pickingAColor() {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("builtin:card");
        ed.sel = ed.skin.elements.findIndex(e => e.props.shape === "rect" && e.props.fill === "auto:dark");
        verify(ed.sel >= 0);
        const layers = ed.skin.elements.length, steps = ed.undoStack.length;
        const field = all(win.contentItem, i => i.visible && i.pick !== undefined && i.isAuto)[0];
        verify(field);
        tryVerify(() => Qt.colorEqual(field.resolved, ed.now.dark), 10000); // (as on the stage: the sample's album)
        field.pick();
        const pop = all(field, i => i.item && i.item.choose !== undefined)[0].item;
        tryVerify(() => pop.opened && pop.contentItem.visible, 10000);
        verify(Qt.colorEqual(pop.from, field.resolved));
        const shades = pop.contentItem.children[0];
        tryVerify(() => shades.activeFocus, 10000);

        mousePress(shades, 10, 10);
        for (const x of [60, 120, 200]) {
            mouseMove(shades, x, 20, -1, Qt.LeftButton);
            compare(ed.selEl.props.fill, pop.code);
        }
        mouseRelease(shades, 200, 20);
        verify(pop.saturation > 0.8 && pop.brightness > 0.8 && pop.opened);
        compare(ed.undoStack.length, steps + 1);
        const before = pop.saturation;
        keyClick(Qt.Key_Left);
        verify(pop.saturation < before);
        keyClick(Qt.Key_Delete);
        compare(ed.skin.elements.length, layers);

        // Down to white and back: the hue is still the one it was.
        const hue = pop.hue;
        mouseClick(shades, 1, 1);
        mouseClick(shades, 200, 20);
        verify(Math.abs(pop.hue - hue) < 0.01);

        // A code typed there, Enter: taken, and the picker is done.
        const box = all(pop.contentItem, i => i.stored !== undefined)[0];
        typeOver(box, "#20406080");
        keyClick(Qt.Key_Return);
        compare(ed.selEl.props.fill, "#80204060");
        tryVerify(() => all(field, i => i.item && i.item.choose !== undefined).length === 0, 10000);
        ed.undo();
        verify(ed.selEl.props.fill !== "#80204060");

        // Among the player's colors, the one there is has a mark.
        ed.mutate(e => e.props.fill = "#123456", "p.fill");
        field.pick();
        const again = all(field, i => i.item && i.item.choose !== undefined)[0].item;
        tryVerify(() => again.opened, 10000);
        const marked = all(again.contentItem, i => i.modelData !== undefined && i.background.marked);
        compare(marked.length, 1);
        compare(marked[0].modelData, "#ff123456");
        again.close();
        ed.dirty = false;
        win.close();
    }

    // It offers the colors the player has, starts see-through "none" off as a color that can be seen,
    // and stays inside the window wherever the field is.
    function test_pickerBesideItsField() {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("");
        ed.addElement("frame");
        ed.mutate(e => { e.props.fillType = "solid"; e.props.fill = "#ff123456"; }, "p.fill");
        ed.addElement("text");
        ed.mutate(e => e.props.color = "#80abcdef", "p.color");
        ed.sel = -1;
        waitForRendering(win.contentItem);
        const fields = all(win.contentItem, i => i.visible && i.pick !== undefined && i.isAuto !== undefined);
        compare(fields.length, 2); // (the two effects of the whole player)
        for (const field of fields) {
            let view = field;
            while (view.contentY === undefined)
                view = view.parent;
            for (const end of [0, view.contentHeight - view.height]) {
                view.contentY = Math.max(0, Math.min(end, view.contentHeight - view.height));
                if (field.mapToItem(view, 0, 0).y < 0 || field.mapToItem(view, 0, 0).y > view.height - 32)
                    continue;
                field.pick();
                const holder = all(field, i => i.item && i.item.choose !== undefined)[0], pop = holder.item;
                tryVerify(() => pop.opened, 10000);
                verify(pop.others.indexOf("#ff123456") >= 0 && pop.others.indexOf("#80abcdef") >= 0);
                const at = pop.contentItem.mapToItem(win.contentItem, 0, 0);
                verify(at.x >= 8 && at.y >= 8, at);
                verify(at.x + pop.contentItem.width <= win.width - 8 && at.y + pop.contentItem.height <= win.height - 8, at);
                const shades = pop.contentItem.children[0];
                mouseClick(shades, shades.width - 1, 1);
                verify(field.value.length === 9 || field.value.length === 7, field.value);
                compare(Qt.color(field.value).a, 1);
                keyClick(Qt.Key_Escape);
                tryVerify(() => !holder.item, 10000);
                field.edited("");
            }
        }
        ed.dirty = false;
        win.close();
    }

    // A picture brought into the player is on the panel's list at once, and chosen there.
    function test_importedPictureOnTheList() {
        const win = openEditor(), ed = win.editor;
        ed.startFrom("");
        ed.addElement("sticker");
        const list = all(win.contentItem, i => i.visible && i.custom !== undefined && i.currentText !== undefined)[0];
        verify(list);
        const name = ed.storeAsset("mine.png", "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==");
        ed.mutate(e => e.props.src = "asset:" + name, "p.src");
        tryCompare(list, "currentText", "mine.png (in this player)");
        ed.dirty = false;
        win.close();
    }

    function test_useAnotherPlayerDuringPreview() {
        const win = openEditor();
        win.editor.livePreview = true;
        win.showPage("gallery");
        const gallery = all(win.contentItem, i => !!i.useSkin)[0];
        const before = Skins.activeSkinId, shown = Floating.shown;
        gallery.useSkin(before === "builtin:vu" ? "builtin:card" : "builtin:vu", "Another");
        const preview = app.previewSkin;
        Skins.activeSkinId = before;
        Floating.shown = shown;
        win.close();
        verify(preview === null);
    }

    // Half a code, and away: the box says the color there is, not what was typed.
    function test_halfAColorCode() {
        const field = createTemporaryObject(colorComp, tc), box = all(field, i => i.cursorPosition !== undefined)[0];
        typeOver(box, "#12");
        box.focus = false;
        tryCompare(box, "text", "#00ff88", 10000);
    }

    function test_halfAnHour() {
        AutoSwitch.enabled = true;
        AutoSwitch.setNight(true, "22:00", "07:00", "");
        const ed = createTemporaryObject(nightComp, tc), box = all(ed, i => i.cursorPosition !== undefined && i.text === "22:00")[0];
        typeOver(box, "9");
        box.focus = false;
        tryCompare(box, "text", "22:00", 10000);
        AutoSwitch.setNight(false, "22:00", "07:00", "");
        AutoSwitch.enabled = false;
    }

    // A font from 1.4 that isn't installed still has its own name in the file.
    function test_missingFontKeepsItsName() {
        const row = createTemporaryObject(weightComp, tc, { field: { k: "font", l: "Font", t: "font" }, value: "Fredoka" });
        const box = all(row, i => i.valueRole === "value")[0];
        compare(box.displayText, "Fredoka");
        row.value = "";
        compare(box.currentIndex, 0);
    }

    // Players keep a weight as 600 or as "600": both have a name; any other is said as it is.
    function test_weightHasAName() {
        const row = createTemporaryObject(weightComp, tc, { value: 600 }), box = all(row, i => i.displayText !== undefined && i.currentIndex !== undefined)[0];
        compare(box.displayText, "Semibold");
        row.value = "400";
        compare(box.displayText, "Regular");
        row.value = "800";
        compare(box.displayText, "800");
    }
}
