import QtQuick
import QtTest
import Necos

// A player at rest draws nothing: once the music pauses (and whatever was moving has stopped),
// its window asks for no more frames.
TestCase {
    id: tc
    name: "Rest"
    when: windowShown

    Component {
        id: playerWindow
        Window {
            id: win
            property var skin
            property bool playing: true
            property int frames: 0
            property alias now: renderer.now
            property alias player: renderer
            width: renderer.width
            height: renderer.height
            visible: true
            color: "transparent"
            onFrameSwapped: frames++
            SkinRenderer {
                id: renderer
                skin: win.skin
                demo: true
                forceDemo: true
                running: win.playing
            }
        }
    }

    // A title too long for its box, which scrolls while the music plays.
    function marquee() {
        return { canvas: { width: 120, height: 60 }, assets: {},
                 elements: [{ type: "text", x: 5, y: 5, w: 60, h: 24, props: { text: "{title} {artist}", overflow: "marquee" } },
                            { type: "particles", x: 0, y: 30, w: 120, h: 30, props: { kind: "hearts", rate: 8 } }] };
    }

    // What only shows while paused starts its animation at rest: it has to stay still.
    function pausedOnly() {
        return { canvas: { width: 160, height: 60 }, assets: {},
                 elements: [{ type: "sticker", x: 0, y: 0, w: 60, h: 60, show: "paused", props: { kind: "cat" } },
                            { type: "text", x: 70, y: 10, w: 80, h: 30, show: "paused", anim: { type: "float" }, props: { text: "zzz" } }] };
    }

    // A cassette, a dial and a landscape: what follows the song, spins like a motor or slides by.
    function machine() {
        const box = { shape: "rect", fillType: "solid", fill: "#ff3366cc", strokeType: "none" };
        return { canvas: { width: 300, height: 100 }, assets: { t: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAgAAAAECAIAAAA8r+mnAAAAFklEQVR42mO8w4AAKgwIHhMDDkC6BACsUAHkIrV/aQAAAABJRU5ErkJggg==" },
                 elements: [{ type: "frame", x: 0, y: 0, w: 20, h: 20, props: box, follow: { source: "position", x: 40, turn: 20, originY: 1 } },
                            { type: "frame", x: 100, y: 0, w: 6, h: 40, props: box, follow: { source: "vu", turn: 90, originY: 1 } },
                            { type: "frame", x: 150, y: 0, w: 40, h: 40, props: box, anim: { type: "spin", when: "music" } },
                            { type: "cover", x: 200, y: 0, w: 40, h: 40, props: { spin: true, look: "halftone" } },
                            { type: "sticker", x: 0, y: 60, w: 300, h: 32, props: { src: "asset:t", fit: "tile", tileHeight: 32, scrollX: -40 } }] };
    }

    function test_pausedPlayerStopsDrawing_data() {
        return [
            { tag: "particles and kitty", id: "old:fluffy-cloud", startPaused: false },
            { tag: "particles and pulsing text", id: "old:webcore", startPaused: false },
            { tag: "scrolling title", id: "", startPaused: false },
            { tag: "scrolling title, never played", id: "", startPaused: true },
            { tag: "shown while paused", id: "paused", startPaused: false },
            { tag: "follows, spins and slides", id: "machine", startPaused: false },
        ];
    }

    function test_pausedPlayerStopsDrawing(data) {
        const skin = data.id === "paused" ? pausedOnly() : data.id === "machine" ? machine() : data.id ? JSON.parse(TestFiles.oldPlayer(data.id.slice(4))) : marquee();
        const w = createTemporaryObject(playerWindow, tc, { skin: skin, playing: !data.startPaused });
        verify(w);
        w.now.demoPlaying = !data.startPaused;
        wait(700);
        w.now.demoPlaying = false;
        w.playing = false;
        wait(300);
        w.now.demoTrack += 1; // a new song while paused (next, on a paused player)
        wait(2000);
        tryVerify(() => { w.frames = 0; wait(1000); return w.frames === 0; }, 6000, "nothing is drawn for a whole second");
    }

    // A layer that isn't showing holds still, whatever the music does: moving it would keep the
    // whole app awake 60 times a second for nobody. It goes on when it shows up.
    function test_hiddenLayersHoldStill() {
        const skin = machine();
        skin.elements = [Object.assign({}, skin.elements[4], { show: "hover" })];
        const w = createTemporaryObject(playerWindow, tc, { skin: skin });
        const strip = w.player.hostAt(0).content;
        tryVerify(() => !strip.visible, 10000);
        const x = strip.slideX;
        wait(300);
        compare(strip.slideX, x);
        w.player.hovered = true;
        tryVerify(() => strip.slideX !== x, 10000);
    }

    // What moves a hair at a time is drawn when the song's time comes (4 times a second), not 60.
    function test_slowThingsAreDrawnSeldom() {
        const skin = machine();
        skin.elements = [skin.elements[0]];
        skin.window = { songChange: "none" };
        const w = createTemporaryObject(playerWindow, tc, { skin: skin });
        wait(600);
        tryVerify(() => { w.frames = 0; wait(500); return w.frames <= 4; }, 10000, "it comes to rest");
        w.frames = 0;
        wait(2000);
        verify(w.frames >= 4 && w.frames <= 12, w.frames + " frames in 2 s");
    }
}
