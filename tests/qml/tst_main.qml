import QtQuick
import QtTest
import Necos

// The app root (the floating player): what it shows when the player in use can't be read.
TestCase {
    id: tc
    name: "Main"
    when: windowShown

    Component {
        id: mainComp
        Main {}
    }

    function playerJson(name) {
        return JSON.stringify({ format: "necos-miniplayer-skin", version: 1, meta: { name: name }, canvas: { width: 200, height: 80 },
                                assets: {}, elements: [{ type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" } }] });
    }

    // Broken for a moment (a sync tool, a text editor): the default player is shown, but the one
    // you picked stays picked and comes back once it can be read. Only a player that is gone for
    // good is replaced for real.
    function test_brokenActivePlayerShowsTheDefaultMeanwhile() {
        const id = Skins.saveSkin(playerJson("Soon Broken"));
        verify(id.length > 0);
        const path = Skins.skinsFolder + "/" + id + ".neco";
        Skins.activeSkinId = id;
        const app = createTemporaryObject(mainComp, tc);
        verify(app);
        compare(app.skin.meta.name, "Soon Broken");
        const activeChanges = signalSpy.createObject(tc, { target: Skins, signalName: "activeSkinIdChanged" });

        verify(TestFiles.write(path, "{\"format\": \"necos-miniplayer-skin\", \"elem"));
        app.loadActive();
        verify(app.showingFallback);
        compare(app.skin.id, Skins.defaultSkinId);
        compare(Skins.activeSkinId, id); // not given up (nor remembered as a new pick)
        compare(activeChanges.count, 0);

        // Fixed: it comes back by itself.
        verify(TestFiles.write(path, playerJson("Soon Broken")));
        tryCompare(app, "showingFallback", false, 3000);
        compare(app.skin.meta.name, "Soon Broken");

        // Broken, then deleted: now the default takes its place.
        verify(TestFiles.write(path, "junk"));
        app.loadActive();
        verify(app.showingFallback);
        verify(TestFiles.remove(path));
        tryCompare(Skins, "activeSkinId", Skins.defaultSkinId, 3000);
        verify(!app.showingFallback);
        compare(app.skin.id, Skins.defaultSkinId);
        activeChanges.destroy();
        Skins.setFavorite(id, false);
    }

    Component {
        id: signalSpy
        SignalSpy {}
    }
}
