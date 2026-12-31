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

    // Lyrics are only looked up while they are on screen: not just because the window is open.
    // (A stand-in for the app window: the real one is tested with the editor.)
    QtObject {
        id: windowStub
        property bool visible: true
        property int visibility: Window.Windowed
        property QtObject editorPage: QtObject { property bool showsLyrics: false }
    }
    function test_lyricsOnlyWhileShown() {
        // (the lyrics view going away while it waits to lay itself out is quiet about it)
        failOnWarning(/invalid context/);
        failOnWarning(/is not a function/);
        Skins.activeSkinId = "builtin:lyric-sheet";
        const app = createTemporaryObject(mainComp, tc);
        verify(!app.overlay.visible);
        compare(Lyrics.active, false);
        app.mainWindow = windowStub; // the gallery is open
        compare(Lyrics.active, false); // the gallery's cards only sing sample lines
        windowStub.editorPage.showsLyrics = true; // the editor's stage shows the Lyrics Card
        compare(Lyrics.active, true);
        verify(Audio.active);
        verify(Media.watchSystemVolume);
        windowStub.visibility = Window.Minimized;
        verify(!Audio.active);
        verify(!Media.watchSystemVolume);
        verify(!Lyrics.active);
        windowStub.visibility = Window.Windowed;
        verify(Lyrics.active);
        windowStub.visible = false;
        compare(Lyrics.active, false);
        app.mainWindow = null;
        Skins.activeSkinId = Skins.defaultSkinId;
    }

    Component {
        id: surfaceComp
        Surface { width: 120; height: 60 }
    }
    function test_surfaceEdgeFollowsDialog() {
        const s = createTemporaryObject(surfaceComp, tc);
        verify(s);
        const edge = s.children[0];
        verify(edge.z < 0 && edge.y > 0);
        s.width = 240;
        compare(edge.width, s.width);
        compare(edge.height, s.height);
        compare(edge.radius, s.radius);
        const src = TestFiles.read(":/qt/qml/Necos/Elevation.qml");
        verify(src.length > 0);
        verify(!src.includes("RectangularShadow"));
    }

    Component {
        id: signalSpy
        SignalSpy {}
    }
}
