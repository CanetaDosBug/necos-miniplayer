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
