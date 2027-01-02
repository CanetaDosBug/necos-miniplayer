import QtQuick
import QtQuick.Controls
import QtTest
import Necos

// The gallery as a person uses it: clicks that land on a player's buttons, a copy, a search, the
// arrow keys with the mouse left lying on the shelf, the questions it asks.
TestCase {
    id: tc
    name: "GalleryUse"
    width: 800
    height: 600
    visible: true
    when: windowShown

    Component { id: windowComp; AppWindow {} }
    Component { id: askComp; ConfirmDialog {} }

    function init() {
        for (const s of Skins.listSkins().filter(s => !s.builtin))
            Skins.deleteSkin(s.id);
    }
    function cleanup() { AppInfo.dismissWelcomeStrip(); } // (kept from one run to the next)
    function all(item, pick, out = []) {
        if (pick(item))
            out.push(item);
        for (const c of item.children)
            all(c, pick, out);
        return out;
    }
    function openGallery() { // [the window, its gallery]
        const win = createTemporaryObject(windowComp, tc);
        win.show();
        win.requestActivate();
        tryVerify(() => win.active, 10000);
        const gallery = all(win.contentItem, i => i.arranged !== undefined)[0];
        tryVerify(() => gallery.found > 0, 10000);
        // The shelf is built again once the window has its size: not before it was drawn.
        win.update();
        verify(waitForRendering(gallery, 10000));
        return [win, gallery];
    }

    // The shelf is built again while the copy is made: it is still said, and shown.
    function test_aCopyShowsUp() {
        const [win, gallery] = openGallery();
        gallery.goToId("builtin:card");
        tryVerify(() => gallery.chosen && gallery.chosen.skinId === "builtin:card", 10000);
        gallery.chosen.duplicate();
        const copy = Skins.listSkins().find(s => !s.builtin);
        verify(copy);
        verify(all(win.contentItem, i => i.actionText !== undefined)[0].shown);
        tryCompare(gallery, "focusedId", copy.id, 10000);
        verify(gallery.focused.activeFocus);
        win.close();
    }

    // The keys work from the moment the window opens: an arrow goes to the player in use, Ctrl+F to
    // the search.
    function test_keysFromTheStart() {
        const [win, gallery] = openGallery();
        tryVerify(() => !!win.activeFocusItem && win.activeFocusItem.wait !== undefined, 10000);
        keyClick(Qt.Key_Right);
        tryVerify(() => gallery.focusedId === Skins.activeSkinId && gallery.focused.activeFocus, 10000);
        keyClick(Qt.Key_F, Qt.ControlModifier);
        tryVerify(() => win.typing, 10000);
        for (const c of "cassette")
            keyClick(c);
        tryVerify(() => gallery.found > 0 && gallery.found < 5, 10000);
        keyClick(Qt.Key_Return);
        tryCompare(gallery, "focusedId", "builtin:cassette", 10000);
        win.close();
    }

    // A wider window builds the shelf again: the player with the keyboard keeps it, as long as it is
    // still in sight (the first one is).
    function test_keyboardInAWiderWindow() {
        const [win, gallery] = openGallery(), opened = gallery.rows;
        win.minimumWidth = 600; // (on a small screen it can't get any wider than it opens)
        win.width = 700;
        tryVerify(() => gallery.rows !== opened, 10000);
        const id = gallery.rows.find(r => !!r.items).items[0].id;
        gallery.goToId(id);
        tryVerify(() => gallery.focusedId === id && gallery.focused.activeFocus, 10000);
        const before = gallery.focused, rows = gallery.rows;
        win.width = 960;
        tryVerify(() => gallery.rows !== rows, 10000);
        tryVerify(() => gallery.focused && gallery.focused !== before && gallery.focused.activeFocus, 10000);
        compare(gallery.focused.skinId, id);
        verify(gallery.focused.byKeyboard);
        tryCompare(gallery.focused, "chosen", true, 10000);
        win.close();
    }

    // Scrolled away with the mouse, it stays away; the next key goes back to it.
    function test_keyboardScrolledAway() {
        const [win, gallery] = openGallery();
        gallery.goToId(gallery.rows.find(r => !!r.items).items[0].id);
        tryVerify(() => gallery.focused && gallery.focused.activeFocus, 10000);
        const id = gallery.focusedId, list = all(win.contentItem, i => !!i.positionViewAtEnd)[0];
        list.positionViewAtEnd();
        tryVerify(() => !gallery.focused, 10000);
        const far = list.contentY;
        verify(far > 500);
        wait(100);
        compare(list.contentY, far);
        keyClick(Qt.Key_Down);
        tryVerify(() => gallery.focused && gallery.focused.activeFocus && gallery.focused.skinId === id, 10000);
        verify(list.contentY < far);
        win.close();
    }

    function test_homeAfterScrollingAway() {
        const [win, gallery] = openGallery();
        gallery.goToId("builtin:deck");
        tryVerify(() => gallery.focused && gallery.focused.activeFocus, 10000);
        const list = all(win.contentItem, i => !!i.positionViewAtEnd)[0];
        list.positionViewAtEnd();
        tryVerify(() => win.activeFocusItem?.waiting, 10000);
        keyClick(Qt.Key_Home);
        compare(gallery.focusedId, gallery.rows.find(r => r.items).items[0].id);
        win.close();
    }

    function test_tabWithTheMouseElsewhere() {
        const [win, gallery] = openGallery();
        gallery.goToId("builtin:card");
        const card = gallery.focused, other = gallery.cardAt(card.shelfRow.index, 1);
        const at = other.mapToItem(win.contentItem, other.place.w / 2, other.line - other.place.h / 2);
        mouseMove(win.contentItem, at.x, at.y);
        mouseMove(win.contentItem, at.x + 2, at.y);
        tryCompare(gallery, "chosen", other, 10000);
        keyClick(Qt.Key_Tab);
        verify(card.focusInside && !card.activeFocus);
        compare(gallery.chosen, card);
        win.close();
    }

    // The mouse points at one player, the keyboard stands on another: the menu key is for that one.
    function test_menuKeyWithTheMouseElsewhere() {
        const [win, gallery] = openGallery();
        gallery.goToId("builtin:card");
        tryVerify(() => gallery.focused && gallery.focused.chosen, 10000);
        const card = gallery.focused, other = gallery.cardAt(card.shelfRow.index, 1);
        const at = other.mapToItem(win.contentItem, other.place.w / 2, other.line - other.place.h / 2);
        mouseMove(win.contentItem, at.x, at.y);
        mouseMove(win.contentItem, at.x + 2, at.y);
        tryCompare(gallery, "chosen", other, 10000);
        keyClick(Qt.Key_F10, Qt.ShiftModifier);
        tryVerify(() => card.menuOpen, 10000);
        compare(gallery.chosen, card);
        keyClick(Qt.Key_Escape);
        tryVerify(() => !card.menuOpen, 10000);
        win.close();
    }

    // Esc empties the search, and then goes on to the shelf: the keyboard is never nowhere.
    function test_escInTheSearch() {
        const [win, gallery] = openGallery();
        const field = all(win.contentItem, i => i.placeholderText === "Search players…")[0];
        field.forceActiveFocus();
        keyClick(Qt.Key_V);
        compare(gallery.search, "v");
        keyClick(Qt.Key_Escape);
        compare(gallery.search, "");
        compare(field.text, "");
        verify(field.activeFocus);
        keyClick(Qt.Key_Escape);
        tryVerify(() => gallery.focused && gallery.focused.activeFocus, 10000);
        win.close();
    }

    // With no matches the shelf has nowhere to send Tab.
    function test_tabPastAnEmptyShelf() {
        const [win, gallery] = openGallery();
        gallery.search = "unmatchedxyz";
        compare(gallery.found, 0);
        const button = text => all(gallery, i => i.text === text && !!i.clicked)[0];
        button("New player").forceActiveFocus();
        keyClick(Qt.Key_Tab);
        verify(button("Show all players").activeFocus);
        keyClick(Qt.Key_Return);
        compare(gallery.search, "");
        win.close();
    }

    // What is found has no title above it: it stands clear of the toolbar, with its focus ring.
    function test_whatIsFoundHasAir() {
        const [win, gallery] = openGallery();
        gallery.search = "teletext";
        compare(gallery.found, 1);
        tryVerify(() => { const c = gallery.cardAt(0, 0); return !!c && c.y + c.line - c.place.h >= 8; }, 10000);
        win.close();
    }

    // The keys scroll the shelf under a mouse that lies still: the buttons stay with the keyboard.
    function test_keysWithTheMouseLyingThere() {
        const [win, gallery] = openGallery();
        gallery.goToId("builtin:card");
        tryVerify(() => !!gallery.chosen, 10000);
        const row = gallery.chosen.shelfRow.index, other = gallery.cardAt(row, 1);
        const at = other.mapToItem(win.contentItem, other.place.w / 2, other.line - other.place.h / 2);
        keyClick(Qt.Key_End);
        tryVerify(() => gallery.focusedId !== "builtin:card", 10000);
        mouseMove(win.contentItem, at.x, at.y);
        wait(200);
        keyClick(Qt.Key_Home);
        tryVerify(() => gallery.focusedId === "builtin:card", 10000);
        wait(400);
        compare(gallery.chosen.skinId, "builtin:card");
        mouseMove(win.contentItem, at.x + 3, at.y); // it moved: now it says who
        tryVerify(() => gallery.chosen === gallery.cardAt(row, 1), 10000);
        win.close();
    }

    // The player with the keyboard on it goes to the trash: the keyboard goes on to the one beside.
    function test_keyboardAfterARemoval() {
        const [win, gallery] = openGallery();
        const ids = ["One", "Two"].map(name => {
            const skin = JSON.parse(Skins.loadSkin("builtin:card"));
            return Skins.saveSkin(JSON.stringify(Object.assign(skin, { id: "", meta: { name: name } })));
        });
        gallery.goToId(ids[0]);
        tryVerify(() => gallery.focusedId === ids[0] && gallery.focused.activeFocus, 10000);
        gallery.focused.remove();
        for (let i = 0; i < 2; ++i) { // (tests have no trash: it asks again, to delete it for good)
            tryVerify(() => gallery.confirm.opened, 10000);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Return);
        }
        tryVerify(() => !gallery.confirm.visible, 10000);
        tryVerify(() => gallery.focusedId === ids[1] && gallery.focused.activeFocus, 10000);
        compare(Skins.listSkins().filter(s => !s.builtin).length, 1);
        win.close();
    }

    // What a player is, told under it, goes with the gallery: it doesn't hang over the next page.
    function test_whatAPlayerIsGoesWithThePage() {
        const [win, gallery] = openGallery();
        let root = win.contentItem;
        while (root.parent)
            root = root.parent;
        gallery.goToId("builtin:card");
        tryVerify(() => !!gallery.chosen, 10000);
        const row = gallery.chosen.shelfRow.index, card = gallery.cardAt(row, 1);
        verify(card.description !== "");
        const at = card.mapToItem(win.contentItem, card.place.w / 2, card.line - card.place.h / 2);
        mouseMove(win.contentItem, at.x - 1, at.y);
        mouseMove(win.contentItem, at.x, at.y);
        const told = () => all(root, i => i.visible && String(i.text).endsWith(card.description)).length;
        tryVerify(() => told() > 0, 10000, "it is told");
        win.showPage("liked");
        tryCompare(gallery, "visible", false, 10000);
        tryVerify(() => told() === 0, 1000, "and gone with the page");
        win.close();
    }

    // The tip every button shares says things as they are written, on the surface of the menus.
    function test_theTipOfAButton() {
        const [win] = openGallery();
        let root = win.contentItem;
        while (root.parent)
            root = root.parent;
        const tab = all(root, i => i.shortcut === "Ctrl+2")[0], tip = tab.ToolTip.toolTip;
        const at = tab.mapToItem(win.contentItem, tab.width / 2, tab.height / 2);
        mouseMove(win.contentItem, at.x - 1, at.y);
        mouseMove(win.contentItem, at.x, at.y);
        tryVerify(() => tip.visible && tip.text === "Ctrl+2", 10000);
        compare(tip.contentItem.textFormat, Text.PlainText);
        verify(Qt.colorEqual(tip.background.color, Theme.panel) && tip.background.radius > 0);
        verify(Qt.colorEqual(tip.background.border.color, Theme.ringStrong));
        win.close();
    }

    // The tips live in the gallery: asked for in the settings over another page, they are shown.
    function test_tipsAgain() {
        const [win] = openGallery();
        win.showPage("liked");
        win.showPage("settings");
        let root = win.contentItem;
        while (root.parent) // (dialogs stand beside the page)
            root = root.parent;
        const again = () => all(root, i => i.text === "Show the welcome tips again")[0];
        tryVerify(() => !!again(), 10000);
        again().clicked();
        compare(win.page, "gallery");
        verify(AppInfo.welcomeStrip);
        win.close();
    }

    function test_enterAnswers_data() {
        return [{ tag: "save first?", danger: false, said: 1 }, { tag: "to the trash?", danger: true, said: 0 }];
    }
    function test_enterAnswers(data) {
        const ask = createTemporaryObject(askComp, tc);
        let said = 0;
        tc.Window.window.requestActivate();
        ask.ask("Well?", { yes: "Yes", danger: data.danger }, () => said++);
        tryVerify(() => ask.opened, 10000);
        keyClick(Qt.Key_Return);
        compare(said, data.said);
        ask.close();
    }
}
