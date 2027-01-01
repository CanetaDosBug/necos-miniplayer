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

    function test_reopenAsTheWindowCloses() {
        const app = createTemporaryObject(mainComp, tc);
        app.openGallery();
        app.mainWindow.close();
        app.openEditor();
        wait(0); // let the old window go
        verify(app.mainWindow && app.mainWindow.visible && app.mainWindow.editor);
        app.mainWindow.close();
    }

    function test_theWindowComesBackFromTheTaskbar() {
        const app = createTemporaryObject(mainComp, tc);
        app.openGallery();
        const w = app.mainWindow;
        for (const shape of [Window.Windowed, Window.Maximized]) {
            w.visibility = shape;
            tryCompare(w, "visibility", shape);
            w.showMinimized();
            tryCompare(w, "visibility", Window.Minimized);
            app.openLiked();
            compare(app.mainWindow, w);
            tryCompare(w, "visibility", shape);
        }
        w.close();
    }

    // Opened with nothing playing, the window shows a sample song, which gives way to a real one:
    // the bars would go on dancing to the pretend beat. Switched on by hand, it stays.
    function test_theSampleGivesWayToMusic() {
        const app = createTemporaryObject(mainComp, tc);
        for (const byHand of [false, true]) {
            app.openGallery();
            verify(Audio.simulate);
            app.mainWindow.beatPicked = byHand;
            TestMusic.play("A song");
            verify(Media.playing);
            compare(Audio.simulate, byHand);
            app.mainWindow.close();
            verify(!Audio.simulate);
            TestMusic.close();
            wait(0); // let the old window go
        }
    }

    Component {
        id: recorderComp
        KeyRecorder {
            property var got: []
            onRecorded: (sequence) => got.push(sequence)
        }
    }
    // A key you also type with would show and hide the player while you write somewhere else.
    function test_shortcutsNeedAHeldKey() {
        const rec = createTemporaryObject(recorderComp, tc);
        const press = (key, held) => {
            rec.got = [];
            rec.listening = false;
            rec.click();
            keyClick(key, held || Qt.NoModifier);
            return rec.got;
        };
        compare(press(Qt.Key_F), []);
        compare(press(Qt.Key_F, Qt.ShiftModifier), []);
        verify(rec.listening);
        compare(press(Qt.Key_Escape), []);
        verify(!rec.listening);
        compare(press(Qt.Key_F5), ["F5"]);
        compare(press(Qt.Key_F, Qt.ControlModifier | Qt.AltModifier), ["Ctrl+Alt+F"]);
        compare(press(Qt.Key_M, Qt.MetaModifier | Qt.ControlModifier | Qt.ShiftModifier), ["Meta+Ctrl+Shift+M"]);
        compare(press(Qt.Key_Backspace), [""]);
    }

    // Saving the player in use starts it over once, not again when the file on disk is seen to have changed.
    function test_savedOnce() {
        const id = Skins.saveSkin(playerJson("Saved")), before = Skins.activeSkinId;
        Skins.activeSkinId = id;
        const app = createTemporaryObject(mainComp, tc);
        let times = 0, seen = 0;
        const count = () => ++times, see = () => ++seen;
        app.skinChanged.connect(count);
        Skins.activeFileChanged.connect(see);
        const skin = JSON.parse(playerJson("Saved again"));
        skin.id = id;
        Skins.saveSkin(JSON.stringify(skin));
        compare(app.skin.meta.name, "Saved again");
        tryVerify(() => seen > 0, 3000);
        compare(times, 1);
        Skins.activeFileChanged.disconnect(see);
        Skins.activeSkinId = before;
        Skins.deleteSkin(id);
    }

    function test_activeFileReplaced() {
        const id = Skins.saveSkin(playerJson("Before"));
        Skins.activeSkinId = id;
        const app = createTemporaryObject(mainComp, tc);
        const path = Skins.skinsFolder + "/" + id + ".neco";
        verify(TestFiles.write(path, playerJson("After")));
        tryVerify(() => app.skin.meta.name === "After", 3000);
        verify(TestFiles.remove(path));
        tryCompare(Skins, "activeSkinId", Skins.defaultSkinId, 3000);
        Skins.setFavorite(id, false);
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
        tryCompare(app, "showingFallback", false, 10000);
        compare(app.skin.meta.name, "Soon Broken");

        // Broken, then deleted: now the default takes its place.
        verify(TestFiles.write(path, "junk"));
        app.loadActive();
        verify(app.showingFallback);
        verify(TestFiles.remove(path));
        tryCompare(Skins, "activeSkinId", Skins.defaultSkinId, 10000);
        verify(!app.showingFallback);
        compare(app.skin.id, Skins.defaultSkinId);
        activeChanges.destroy();
        Skins.setFavorite(id, false);
    }

    // Lyrics are only looked up while they are on screen: not just because the window is open.
    // (A stand-in for the app window: the real one is tested with the editor.)
    QtObject {
        id: windowStub
        property bool onScreen: true
        property bool showsLyrics: false
        property bool showsAudio: false
        property bool showsVolume: false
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
        windowStub.showsLyrics = true; // the editor's stage shows the Lyrics Card
        compare(Lyrics.active, true);
        windowStub.onScreen = false; // minimized
        compare(Lyrics.active, false);
        windowStub.onScreen = true;
        compare(Lyrics.active, true);
        windowStub.showsLyrics = false;
        compare(Lyrics.active, false);
        app.mainWindow = null;
        Skins.activeSkinId = Skins.defaultSkinId;
    }

    // The same for the sound and the volume (which starts a program every two seconds on Linux).
    function test_soundAndVolumeOnlyWhileShown() {
        const id = Skins.saveSkin(playerJson("Still"));
        Skins.activeSkinId = id;
        const app = createTemporaryObject(mainComp, tc);
        app.mainWindow = windowStub;
        verify(!Audio.active && !Media.watchSystemVolume); // an open window is no reason
        windowStub.showsAudio = true;
        verify(Audio.active && !Media.watchSystemVolume);
        windowStub.showsAudio = false;
        windowStub.showsVolume = true;
        verify(!Audio.active && Media.watchSystemVolume);
        windowStub.showsAudio = true;
        windowStub.onScreen = false; // minimized
        verify(!Audio.active && !Media.watchSystemVolume);
        windowStub.onScreen = true;
        verify(Audio.active && Media.watchSystemVolume);
        windowStub.showsAudio = windowStub.showsVolume = false;
        verify(!Audio.active && !Media.watchSystemVolume);
        app.mainWindow = null;
        Skins.activeSkinId = Skins.defaultSkinId;
        Skins.deleteSkin(id);
    }

    // Hidden, the player's song stands still: its progress bar would move 60 times a second for
    // nobody. Shown again, it is where the song is.
    function test_hiddenPlayerHoldsStill() {
        const app = createTemporaryObject(mainComp, tc);
        const find = item => item.now && item.hostAt ? item : [...item.children].reduce((hit, c) => hit || find(c), null);
        const player = find(app.overlay.contentItem), before = Floating.shown;
        verify(player);
        Floating.shown = false;
        app.ready = true;
        tryVerify(() => !app.overlay.visible);
        verify(player.now.frozen && !player.active);
        Floating.shown = true; // (it says hello)
        tryVerify(() => app.overlay.visible, 10000);
        verify(!player.now.frozen);
        Floating.shown = before;
    }

    // The menu takes the mouse, and with it the button's release. Waiting for that one, the player
    // took no notice of the next right click (after a menu closed with Esc).
    function test_rightClickIsLeftToTheMenu() {
        const app = createTemporaryObject(mainComp, tc), before = { shown: Floating.shown, language: Lang.language };
        const find = item => item.doubleTapped && item.visible ? item : [...item.children].reduce((hit, c) => hit || find(c), null);
        Floating.shown = true;
        app.ready = true;
        tryVerify(() => app.overlay.visible, 10000);
        const area = find(app.overlay.contentItem);
        verify(area);
        mousePress(area, area.width / 2, 4, Qt.RightButton);
        verify(!area.pressed);
        Lang.language = Lang.language === "en" ? "pt_BR" : "en"; // (made again in the other language, the menu closes)
        Lang.language = before.language;
        mousePress(area, area.width / 2, 4, Qt.LeftButton);
        verify(area.pressed);
        mouseRelease(area, area.width / 2, 4, Qt.LeftButton);
        verify(!area.pressed);
        Floating.shown = before.shown;
    }

    // Hidden because nothing plays, the player still comes when it is asked for by name, and shows
    // what the editor sends it.
    function test_idlePlayerComesWhenAskedFor() {
        const app = createTemporaryObject(mainComp, tc);
        const before = { shown: Floating.shown, hide: Floating.hideWhenIdle, only: Floating.onlyWithMusic };
        Floating.shown = true;
        Floating.hideWhenIdle = true;
        app.ready = true;
        app.peeking = false; // (it says hello for a moment when it starts)
        app.idleHidden = true;
        verify(!app.wantVisible);
        app.peek();
        verify(app.wantVisible);
        app.peeking = false;
        verify(!app.wantVisible);
        app.previewSkin = app.skin;
        verify(app.wantVisible);
        app.previewSkin = null;
        verify(!app.wantVisible);
        Floating.shown = before.shown;
        Floating.hideWhenIdle = before.hide;
        Floating.onlyWithMusic = before.only;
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
