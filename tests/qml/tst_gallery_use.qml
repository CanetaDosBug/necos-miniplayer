import QtQuick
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
    Component {
        id: shelfComp
        Item { // a player with the gallery's own click area under it
            property int clicks: 0
            property alias player: player
            width: player.width
            height: player.height
            MouseArea { anchors.fill: parent; onClicked: parent.clicks++ }
            SkinRenderer { id: player; demo: true; forceDemo: true; preview: true }
        }
    }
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

    // "Click a player to use it", wherever the click lands: the middle of the tape deck is its
    // play button, and that one paused the music instead.
    function test_aClickPicksThePlayer() {
        const shelf = createTemporaryObject(shelfComp, tc);
        shelf.player.skin = JSON.parse(Skins.loadSkin("builtin:deck"));
        mouseClick(shelf);
        compare(shelf.clicks, 1);
        shelf.player.preview = false; // on the desktop it is a button
        mouseClick(shelf);
        compare(shelf.clicks, 1);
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
