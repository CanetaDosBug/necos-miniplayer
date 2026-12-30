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

    function test_pausedPlayerStopsDrawing_data() {
        return [
            { tag: "particles and kitty", id: "builtin:fluffy-cloud", startPaused: false },
            { tag: "particles and pulsing text", id: "builtin:webcore", startPaused: false },
            { tag: "scrolling title", id: "", startPaused: false },
            { tag: "scrolling title, never played", id: "", startPaused: true },
            { tag: "shown while paused", id: "paused", startPaused: false },
        ];
    }

    function test_pausedPlayerStopsDrawing(data) {
        const skin = data.id === "paused" ? pausedOnly() : data.id ? JSON.parse(Skins.loadSkin(data.id)) : marquee();
        const w = createTemporaryObject(playerWindow, tc, { skin: skin, playing: !data.startPaused });
        verify(w);
        w.now.demoPlaying = !data.startPaused;
        wait(700);
        w.now.demoPlaying = false;
        w.playing = false;
        wait(300);
        w.now.demoTrack += 1; // a new song while paused (next, on a paused player)
        wait(2000);
        w.frames = 0;
        wait(1000);
        compare(w.frames, 0);
    }
}
