import QtQuick
import QtTest
import Necos

// Elements that go with the song: their place, angle, size and opacity follow its time, the volume
// or a VU needle, and what spins with the music starts and stops like a motor.
TestCase {
    id: tc
    name: "Follow"
    width: 500
    height: 300
    visible: true
    when: windowShown

    // A song of our own: nothing here waits for a clock or touches the real volume.
    Component {
        id: songComp
        QtObject {
            property bool playing: true
            property real position: 0
            property real length: 200000
            property real scrub: -1
            property real appVolume: 0
            property bool appMuted: false
            property bool volumeHeld: false
            property bool reduceMotion: false
            property int trackSerial: 0
            function color(c) { return c; }
        }
    }
    Component { id: hostComp; ElementHost { designWidth: 500; designHeight: 300 } }

    function make(el) {
        const song = createTemporaryObject(songComp, tc);
        const h = createTemporaryObject(hostComp, tc, { now: song, el: Object.assign({ type: "frame", x: 100, y: 100, w: 40, h: 80,
            props: { shape: "rect", fillType: "solid", fill: "#ff3366cc", strokeType: "none" } }, el) });
        verify(h);
        return h;
    }

    function test_playingStartsInPlaceAndEasesBothWays() {
        const h = make({ follow: { source: "playing", x: 80 } });
        compare(h.followX, 80);
        let between = 0;
        const look = () => { if (h.followT > 0 && h.followT < 1) ++between; };
        h.followTChanged.connect(look);
        h.now.playing = false;
        compare(h.followT, 1);
        tryCompare(h, "followT", 0, 10000);
        verify(between > 0, "it went there little by little");
        between = 0;
        h.now.playing = true;
        verify(h.followT < 1);
        tryCompare(h, "followT", 1, 10000);
        verify(between > 0, "and back too");
        h.followTChanged.disconnect(look);
        h.now.reduceMotion = true;
        h.now.playing = false;
        compare(h.followT, 0);
    }

    function test_movesTurnsAndGrowsWithTheSong() {
        const h = make({ rotation: 10, follow: { source: "position", x: 100, y: -20, turn: 90, size: 2 } });
        compare(h.followT, 0);
        compare(h.rotation, 10);
        compare(h.scale, 1);
        verify(!h.steady && make({}).steady); // (its text can't use pixel-exact letters)
        h.now.position = 100000; // half-way: too far to jump there
        verify(h.followT < 0.5);
        tryCompare(h, "followX", 50, 10000);
        tryCompare(h, "followY", -10, 10000);
        tryCompare(h, "rotation", 55, 10000);
        fuzzyCompare(h.scale, Math.sqrt(2.5), 1e-4); // half of the area it gains, not of the width
        h.now.position = h.now.length;
        tryCompare(h, "followT", 1, 10000);
        fuzzyCompare(h.scale, 2, 1e-4);
        h.now.length = 0; // a live stream has no end to go to
        tryCompare(h, "followT", 0, 10000);
    }

    // A step too small to see is not animated: nothing has to be drawn between two ticks.
    function test_smallStepsAreNotAnimated() {
        const h = make({ follow: { source: "position", x: 20 } });
        h.now.position = 250;
        compare(h.followT, 250 / h.now.length);
    }

    // What moves a pixel or two between two ticks takes a few steps there, not a picture per frame.
    function test_slowMovesTakeFewSteps() {
        const h = make({ follow: { source: "position", x: 300 } });
        steps.target = h;
        steps.clear();
        h.now.position = 800; // 1.2 pixels
        compare(h.followT, 0);
        tryVerify(() => Math.abs(h.followT - 800 / h.now.length) < 1e-9, 10000);
        verify(steps.count > 1 && steps.count <= 6, steps.count + " steps");
        h.now.position = 1600;
        h.now.scrub = 0.5; // a hand takes it from there
        compare(h.followT, 0.5);
        wait(300);
        compare(h.followT, 0.5);
        steps.target = null;
    }
    SignalSpy { id: steps; signalName: "followTChanged" }

    function test_goesAlongWithTheHand() {
        const h = make({ follow: { source: "position", x: 100 } });
        h.now.scrub = 0.8;
        compare(h.followT, 0.8); // at once
        h.now.scrub = 0.3;
        compare(h.followT, 0.3);
        h.now.scrub = -1; // let go
        tryCompare(h, "followT", 0, 10000);

        const knob = make({ follow: { source: "volume", turn: 270 } });
        knob.now.appVolume = 0.5;
        verify(knob.followT < 0.5);
        tryCompare(knob, "followT", 0.5, 10000);
        knob.now.volumeHeld = true;
        knob.now.appVolume = 0.75;
        compare(knob.followT, 0.75);
        knob.now.volumeHeld = false;
        knob.now.appMuted = true;
        tryCompare(knob, "followT", 0, 10000);
    }

    // "Reduce motion": it still tells how far the song is, without gliding there.
    function test_reduceMotionStillFollows() {
        const h = make({ follow: { source: "position", x: 100 } });
        h.now.reduceMotion = true;
        h.now.position = 100000;
        compare(h.followT, 0.5);
    }

    function test_partOfTheSong_data() {
        return [
            { tag: "a stretch of it", from: 0.25, to: 0.5, at: [[0, 0], [0.25, 0], [0.375, 0.5], [0.5, 1], [1, 1]] },
            { tag: "backwards", from: 1, to: 0, at: [[0, 1], [0.25, 0.75], [1, 0]] },
            { tag: "a switch", from: 0.5, to: 0.5, at: [[0, 0], [0.49, 0], [0.5, 1], [1, 1]] },
        ];
    }
    function test_partOfTheSong(data) {
        const h = make({ follow: { source: "position", x: 100, from: data.from, to: data.to } });
        for (const [part, expected] of data.at) {
            h.now.scrub = part;
            fuzzyCompare(h.followT, expected, 1e-6);
        }
    }

    // Faded out completely it isn't drawn and lets the clicks through.
    function test_fadesOut() {
        const h = make({ opacity: 0.8, click: "playpause", follow: { source: "position", opacity: -1 } });
        fuzzyCompare(h.opacity, 0.8, 1e-6);
        h.now.scrub = 0.4;
        fuzzyCompare(h.opacity, 0.4, 1e-6);
        verify(h.visible);
        h.now.scrub = 0.9;
        compare(h.opacity, 0);
        verify(h.gone && !h.visible);
        h.now.scrub = 0;
        verify(!h.gone && h.visible);
        const rising = make({ opacity: 0, follow: { source: "position", opacity: 1 } });
        verify(rising.gone);
        rising.now.scrub = 1;
        verify(!rising.gone);
        compare(rising.opacity, 1);
    }

    // The chosen point stays where it is while everything turns and grows around it.
    function test_turningPointStaysPut_data() {
        return [
            { tag: "a needle", ox: 0.5, oy: 1, el: { rotation: -45 } },
            { tag: "below the picture", ox: 0.5, oy: 1.6, el: { rotation: 20 } },
            { tag: "a corner", ox: 0, oy: 0, el: {} },
            { tag: "spinning too", ox: 0.2, oy: 0.7, el: { anim: { type: "spin", speed: 4 } } },
            { tag: "swinging too", ox: 0.9, oy: 0.1, el: { anim: { type: "swing", speed: 4 } } },
        ];
    }
    function test_turningPointStaysPut(data) {
        const h = make(Object.assign({ follow: { source: "position", turn: 90, size: 1.7, originX: data.ox, originY: data.oy } }, data.el));
        for (const part of [0, 0.3, 1]) {
            h.now.scrub = part;
            wait(40);
            const p = h.mapToItem(tc, h.width * data.ox, h.height * data.oy);
            fuzzyCompare(p.x, 100 + 40 * data.ox, 0.01);
            fuzzyCompare(p.y, 100 + 80 * data.oy, 0.01);
        }
        // The editor's selection says the same thing as the element (when it isn't dancing).
        if (!data.el.anim) {
            const corner = h.mapToItem(tc, 0, 0), told = h.restPoint(0, 0, h.width, h.height);
            fuzzyCompare(corner.x, 100 + told.x, 0.01);
            fuzzyCompare(corner.y, 100 + told.y, 0.01);
        }
    }

    // It keeps its distance when the player is stretched.
    function test_followsAtAnySize() {
        const h = make({ pin: { h: "scale", v: "scale" }, follow: { source: "position", x: 100, y: 50 } });
        h.viewWidth = 1000;
        h.viewHeight = 600;
        h.now.scrub = 1;
        compare(h.followX, 100 * h.width / 40);
        compare(h.followY, 50 * h.height / 80);
        verify(h.followX > 150);
    }

    function test_vuNeedle() {
        Audio.simulate = true;
        Audio.active = true;
        const h = make({ follow: { source: "vuLeft", turn: 90, originY: 1 } }), r = make({ follow: { source: "vuRight", turn: 90 } });
        tryVerify(() => h.followT > 0.2 && r.followT > 0.2, 10000, "the needles rise");
        fuzzyCompare(h.followT, Audio.vuLeft, 1e-6);
        tryVerify(() => Math.abs(h.followT - r.followT) > 0.01, 10000, "each side has its own");
        const jumpy = make({ react: { source: "vu", rotate: 50 } }); // (reacting to it works too)
        fuzzyCompare(jumpy.rotation, 50 * Audio.vu, 1e-6);
        Audio.active = false;
        tryCompare(h, "followT", 0, 10000);
        compare(Audio.vu, 0);
        Audio.simulate = false;
    }

    // A record: it picks up speed when the music starts, slows down when it stops, and stays there.
    function test_spinsLikeAMotor() {
        const h = make({ anim: { type: "spin", when: "music", speed: 2 } }); // (one turn a second)
        const step = (ms) => { const a = h.rotation; wait(ms); return ((h.rotation - a) % 360 + 360) % 360; };
        tryVerify(() => step(100) > 5, 10000, "it turns");
        h.now.playing = false;
        const slowing = step(200);
        verify(slowing > 5, "it doesn't freeze: " + slowing);
        // (a computer that stalls right then sees more of the turn: once more)
        let moved = 0;
        for (let i = 0, took = 1000; i < 5 && took > 120; ++i) {
            h.now.playing = false;
            tryVerify(() => step(200) === 0, 10000, "it comes to rest");
            const t0 = Date.now();
            h.now.playing = true;
            moved = step(60);
            took = Date.now() - t0;
        }
        verify(moved < 15, "it starts from where it stopped, slowly: " + moved);
        tryVerify(() => step(100) > 20, 10000, "and gets back to its speed");
    }

    function test_spinsTheOtherWay() {
        const h = make({ anim: { type: "spin", speed: 1, reverse: true } });
        tryVerify(() => h.rotation < 0 && h.rotation > -360, 10000);
        const a = h.rotation;
        tryVerify(() => h.rotation < a, 10000);
    }

    function test_keepsItsPoseWhileTheMusicRests() {
        const h = make({ anim: { type: "float", when: "music", speed: 4 } });
        tryVerify(() => h.animY !== 0, 10000);
        h.now.playing = false;
        const y = h.animY;
        wait(150);
        compare(h.animY, y);
        h.now.playing = true;
        tryVerify(() => h.animY !== y, 10000);
    }
}
