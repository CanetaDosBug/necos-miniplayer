import QtQuick
import QtTest
import Necos

// Every control of every built-in player, clicked with the mouse the way people do: at the size it
// was designed for and at the ends of the range of a player that stretches.
TestCase {
    id: tc
    name: "Players"
    width: 900
    height: 700
    visible: true
    when: windowShown

    Component {
        id: rendererComp
        SkinRenderer { demo: true; forceDemo: true; reduceMotion: true }
    }

    function sizesOf(skin) {
        const W = skin.canvas.width, H = skin.canvas.height, w = skin.window || {};
        if (w.resize !== "free")
            return [[W, H]];
        return [[W, H], [w.minWidth || W, w.minHeight || H], [w.maxWidth || W, w.maxHeight || H]];
    }

    // The middle of layer i, or a point along it.
    function pointOn(r, i, along) {
        const h = r.hostAt(i);
        const p = h.mapToItem(r, h.width * (along === undefined ? 0.5 : along), h.height / 2);
        return Qt.point(Math.round(p.x), Math.round(p.y));
    }

    // What each action changes in the sample song.
    function state(now, action) {
        switch (action) {
        case "playpause": return now.playing;
        case "next": case "previous": return now.demoTrack;
        case "like": return now.liked;
        case "shuffle": return now.shuffle;
        case "repeat": return now.loopStatus;
        case "sleep": return now.sleepMinutes;
        case "seekback": case "seekfwd": return now.demoPos;
        }
        return undefined; // (mute and the volume are the computer's own: not touched here)
    }

    // Sets the player up so that layer e is on screen.
    function bringUp(r, e, i) {
        const show = e.show || "always";
        r.now.demoPlaying = !show.startsWith("paused");
        r.now.demoPos = r.now.demoLength * 0.4;
        r.hovered = !["nothover", "pausedrest"].includes(show);
        const h = r.hostAt(i);
        tryVerify(() => h.showFactor === 1, 10000, "'" + e.name + "' appears (" + show + ")");
    }

    // League Gothic is as heavy as letters get, and says so. The letters it lacks (Japanese, Russian…)
    // come from other fonts, in the weight asked for: bold, or they look thin next to it.
    FontLoader { id: gothic; source: "qrc:/fonts/LeagueGothic.ttf" }
    function test_heavyLettersAreAskedForInBold() {
        tryCompare(gothic, "status", FontLoader.Ready);
        compare(gothic.font.weight, Font.Bold);
        const asked = [].concat(...Skins.listSkins().filter(s => s.builtin).map(s => JSON.parse(Skins.loadSkin(s.id)).elements))
                          .filter(e => e.props && e.props.font === "League Gothic").map(e => Number(e.props.weight));
        verify(asked.length > 3);
        verify(asked.every(w => w === Font.Bold), asked.join(" "));
    }

    function test_everyControlAnswers_data() {
        return Skins.listSkins().filter(s => s.builtin).map(s => ({ tag: s.id, id: s.id }));
    }
    function test_everyControlAnswers(data) {
        const skin = JSON.parse(Skins.loadSkin(data.id));
        for (const [w, h] of sizesOf(skin)) {
            const at = data.id + " at " + w + "×" + h + ": ";
            const r = createTemporaryObject(rendererComp, tc, { skin: skin, viewWidth: w, viewHeight: h });
            verify(r, at + "loads");
            wait(60);
            let checked = 0;
            skin.elements.forEach((e, i) => {
                const host = r.hostAt(i), props = e.props || {};
                if (host.gone || !host.fitsView || e.visible === false)
                    return;
                if (e.type === "button") {
                    const before0 = state(r.now, props.action);
                    if (before0 === undefined)
                        return;
                    bringUp(r, e, i);
                    const before = state(r.now, props.action), p = pointOn(r, i);
                    mouseClick(r, p.x, p.y);
                    verify(state(r.now, props.action) !== before, at + "'" + e.name + "' (" + props.action + ") answers at " + p.x + ", " + p.y);
                    checked++;
                } else if (e.type === "progress" && props.interactive !== false && props.style !== "ring"
                           && !/volume/i.test(props.source || "")) { // (the volume is the computer's own)
                    for (const along of [0.8, 0.25]) {
                        bringUp(r, e, i);
                        const p = pointOn(r, i, along);
                        mouseClick(r, p.x, p.y);
                        fuzzyCompare(r.now.demoPos / r.now.demoLength, along, 0.06, at + "'" + e.name + "' seeks");
                    }
                    checked++;
                }
            });
            const lyricsOnly = skin.elements.some(e => e.type === "lyrics");
            verify(checked > 0 || lyricsOnly, at + "has something to click");
            r.destroy();
        }
    }

    // Songs come in every shape: no title, one letter, a hundred of them, other scripts.
    function test_everySongFits_data() { return test_everyControlAnswers_data(); }
    function test_everySongFits(data) {
        const skin = JSON.parse(Skins.loadSkin(data.id));
        const r = createTemporaryObject(rendererComp, tc, { skin: skin });
        const songs = [["", ""], ["A", "B"], ["Peer Gynt Suite No. 1, Op. 46: IV. In the Hall of the Mountain King (Live)", "Royal Concertgebouw Orchestra, Bernard Haitink"],
                       ["荒城の月 (2019 リマスター)", "滝 廉太郎・山田 耕筰"], ["ليالي الأنس في فيينا", "أسمهان"], ["<b>bold</b> & <img src=x>", "a\nb"],
                       ["Donaudampfschifffahrtselektrizitätenhauptbetriebswerkbauunterbeamtengesellschaft", "Wien"]];
        for (const [title, artist] of songs) {
            r.now.demoSays = { title: title, artist: artist };
            wait(20);
            for (let i = 0; i < r.hostCount; ++i) {
                const h = r.hostAt(i);
                verify(isFinite(h.width) && isFinite(h.height), data.id + " keeps its layers' sizes with '" + title + "'");
            }
        }
    }
}
