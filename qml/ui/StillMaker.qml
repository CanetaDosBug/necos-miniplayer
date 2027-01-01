import QtQuick
import "Shelf.js" as Shelf

// Takes the pictures the gallery shows of players at rest. One at a time and out of sight: builds
// the player, waits for its images, keeps a picture of it and lets the player go again.
Item {
    id: maker
    property bool active: true // the gallery is on screen and isn't being scrolled
    property string look       // what else changes a picture (see Skins.still)
    property real ratio: 1     // pixels of the screen per pixel
    property color behind: "transparent"
    property var waiting: []   // the cards without a picture yet, in the order they asked
    property Item card: null   // the one in front of the camera
    property Item player: null
    property int settle: 3     // pictures of it drawn with everything in place, before it is taken
    property int taken: 0      // how many so far
    opacity: 0
    enabled: false

    function want(c) {
        if (c !== card && waiting.indexOf(c) < 0) {
            waiting.push(c);
            next.start();
        }
    }
    function forget(c) { // (its row left the screen)
        waiting = waiting.filter(other => other !== c);
        if (card === c)
            card = null;
    }

    Timer {
        id: next
        interval: 0
        running: maker.active && maker.waiting.length > 0
        onTriggered: {
            if (maker.player || !maker.active || !maker.waiting.length)
                return;
            const c = maker.card = maker.waiting.shift();
            const text = Skins.loadSkin(c.skinId, c.stamp);
            if (!text) {
                maker.done();
                return;
            }
            frame.width = c.areaWidth;
            frame.height = c.areaHeight;
            watch.pictures = watch.ready = 0;
            maker.player = sitter.createObject(frame, { skin: Shelf.atOnce(JSON.parse(text), true), pixelScale: c.k, scale: c.k });
        }
    }
    function done(still, shot) {
        if (player)
            player.destroy();
        player = null;
        const c = card;
        card = null;
        if (c) // (nothing came out of it: its place stays empty)
            c.pictureTaken(still && still.url ? still : { foot: 0 }, shot || null);
        if (waiting.length)
            next.start();
        else
            gc(); // what those players were made of is no longer needed
    }

    Rectangle { id: frame; color: maker.behind }
    Component {
        id: sitter
        SkinRenderer {
            transformOrigin: Item.TopLeft
            demo: true
            forceDemo: true
            preview: true
            running: false
            active: false
            reduceMotion: AppInfo.reduceMotion
            Component.onCompleted: { // the same picture whatever the time and the volume are
                now.clock = new Date(2026, 4, 14, 10, 9);
                now.demoVolume = 0.6;
            }
        }
    }
    FrameAnimation {
        id: watch
        property int pictures: 0 // drawn since the player is there…
        property int ready: 0    // …and since nothing is missing in it
        running: !!maker.player
        onTriggered: {
            if (!maker.active || ready === maker.settle || ++pictures < 300 && Shelf.loading(maker.player) || ++ready < maker.settle)
                return;
            const size = Qt.size(frame.width, frame.height), ratio = maker.ratio, look = maker.look;
            const ok = frame.grabToImage(shot => {
                const still = maker.card ? Skins.keepStill(maker.card.skinId, look, size, ratio, shot, maker.card.stamp) : null;
                if (still && still.again) {
                    ready = 0;
                    return;
                }
                ++maker.taken;
                maker.done(still, shot);
            }, Skins.grabSize(size, ratio));
            if (!ok)
                maker.done();
        }
    }
}
