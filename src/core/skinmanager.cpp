#include "skinmanager.h"
#include "necopack.h"

#include <QBuffer>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QMimeDatabase>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QXmlStreamReader>
#include <algorithm>
#include <cmath>

namespace {
const QString kBuiltinPrefix = QStringLiteral("builtin:");
constexpr qint64 kMaxSkinBytes = 40 * 1024 * 1024;
constexpr qint64 kMaxAssetBytes = 12 * 1024 * 1024;
constexpr qint64 kMaxPackBytes = 120 * 1024 * 1024;
constexpr int kMaxPackPlayers = 100;

const QStringList kElementTypes = {
    QStringLiteral("frame"), QStringLiteral("cover"), QStringLiteral("text"), QStringLiteral("progress"),
    QStringLiteral("button"), QStringLiteral("visualizer"), QStringLiteral("orb"), QStringLiteral("sticker"),
    QStringLiteral("particles"), QStringLiteral("html"), QStringLiteral("liquid"), QStringLiteral("volume"),
    QStringLiteral("lyrics"),
};
// Format 2: one "rect" frame shape with a corner radius (and optional per-corner radii) replaces
// "rect"/"rounded"/"pill"; covers lose "square" (a rectangle with radius 0).
// Format 3: your own SVG shapes fill like SVG does (nonzero unless "fillRule" says "evenodd"), and
// without a viewBox they are measured along their arcs.
constexpr int kFormatVersion = 3;

void migrateFromV1(QJsonObject &el)
{
    QJsonObject props = el.value(QStringLiteral("props")).toObject();
    const QString type = el.value(QStringLiteral("type")).toString();
    if (type == QLatin1String("frame")) {
        const QString shape = props.value(QStringLiteral("shape")).toString(QStringLiteral("rounded"));
        if (shape == QLatin1String("rounded")) {
            props[QStringLiteral("shape")] = QStringLiteral("rect");
        } else if (shape == QLatin1String("rect")) {
            props[QStringLiteral("radius")] = 0;
        } else if (shape == QLatin1String("pill")) {
            props[QStringLiteral("shape")] = QStringLiteral("rect");
            props[QStringLiteral("radius")] = 9999;
        }
    } else if (type == QLatin1String("cover") && props.value(QStringLiteral("shape")).toString() == QLatin1String("square")) {
        props[QStringLiteral("shape")] = QStringLiteral("rounded");
        props[QStringLiteral("radius")] = 0;
    }
    el[QStringLiteral("props")] = props;
}

// Your own SVG shapes from before format 3 keep their look: they were cut with even-odd, and without
// a viewBox an arc counted as its end point ± its radius when the shape was fitted to its box.
void migrateCustomShapes(QJsonObject &el)
{
    QJsonObject props = el.value(QStringLiteral("props")).toObject();
    if (el.value(QStringLiteral("type")).toString() != QLatin1String("frame")
        || props.value(QStringLiteral("shape")).toString() != QLatin1String("custom"))
        return;
    if (!props.contains(QStringLiteral("fillRule")))
        props[QStringLiteral("fillRule")] = QStringLiteral("evenodd");
    // (the same test as SvgPath.parseViewBox: four numbers, a width and a height above 0)
    const QStringList vb = props.value(QStringLiteral("viewBox")).toString().trimmed().split(QRegularExpression(QStringLiteral("[\\s,]+")));
    bool viewBox = vb.size() == 4;
    for (int i = 0; viewBox && i < 4; ++i) {
        bool ok = false;
        const double n = vb[i].toDouble(&ok);
        viewBox = ok && std::isfinite(n) && (i < 2 || n > 0);
    }
    if (!viewBox && props.value(QStringLiteral("path")).toString().contains(QRegularExpression(QStringLiteral("[Aa]"))))
        props[QStringLiteral("legacyBounds")] = true;
    el[QStringLiteral("props")] = props;
}

// Lyrics before 1.4: "lines" ("1" or "3") became how many lines before/after, and the
// "karaoke" switch the kind of highlight.
void migrateLyrics(QJsonObject &el)
{
    if (el.value(QStringLiteral("type")).toString() != QLatin1String("lyrics"))
        return;
    QJsonObject props = el.value(QStringLiteral("props")).toObject();
    if (!props.contains(QStringLiteral("lines")) && !props.contains(QStringLiteral("karaoke")))
        return;
    // Those players cut or shrank long lines: they keep doing so.
    if (!props.contains(QStringLiteral("overflow")))
        props[QStringLiteral("overflow")] = QStringLiteral("shrink");
    if (props.contains(QStringLiteral("lines"))) {
        const int around = props.value(QStringLiteral("lines")).toString() == QLatin1String("1") ? 0 : 1;
        if (!props.contains(QStringLiteral("linesBefore")))
            props[QStringLiteral("linesBefore")] = around;
        if (!props.contains(QStringLiteral("linesAfter")))
            props[QStringLiteral("linesAfter")] = around;
        props.remove(QStringLiteral("lines"));
    }
    if (props.contains(QStringLiteral("karaoke"))) {
        if (!props.contains(QStringLiteral("highlight")))
            props[QStringLiteral("highlight")] = props.value(QStringLiteral("karaoke")).toBool() ? QStringLiteral("auto") : QStringLiteral("none");
        props.remove(QStringLiteral("karaoke"));
    } else if (!props.contains(QStringLiteral("highlight"))) {
        props[QStringLiteral("highlight")] = QStringLiteral("none"); // it was off unless turned on
    }
    el[QStringLiteral("props")] = props;
}

// Order in which the built-in templates appear in the gallery.
const QStringList kBuiltinOrder = {
    QStringLiteral("bubblegum"), QStringLiteral("matinee"), QStringLiteral("fluffy-cloud"), QStringLiteral("cassette"),
    QStringLiteral("herbarium"), QStringLiteral("aurora"), QStringLiteral("daylight"), QStringLiteral("neon-hud"),
    QStringLiteral("clean-card"), QStringLiteral("sakura"), QStringLiteral("calculator"), QStringLiteral("night-drive"),
    QStringLiteral("neco-says"), QStringLiteral("blueprint"), QStringLiteral("midnight"), QStringLiteral("folio"),
    QStringLiteral("school-binder"), QStringLiteral("lava-lamp"), QStringLiteral("album-card"), QStringLiteral("night-shift"),
    QStringLiteral("polaroid"), QStringLiteral("neon-alley"), QStringLiteral("retro-radio"), QStringLiteral("jelly"),
    QStringLiteral("matcha"), QStringLiteral("pocket-mp3"), QStringLiteral("ocean"), QStringLiteral("lyric-notebook"),
    QStringLiteral("karaoke-tv"), QStringLiteral("bus-sign"), QStringLiteral("departures"), QStringLiteral("synthwave"),
    QStringLiteral("strawberry-milk"), QStringLiteral("glossy-green"), QStringLiteral("kitty-window"), QStringLiteral("lofi-cafe"),
    QStringLiteral("pulse"), QStringLiteral("rgb-gamer"), QStringLiteral("terminal"), QStringLiteral("pixel-retro"),
    QStringLiteral("cyber-glitch"), QStringLiteral("vinyl-deck"), QStringLiteral("prism"), QStringLiteral("bass-orb"),
    QStringLiteral("chrome-y2k"), QStringLiteral("webcore"), QStringLiteral("glossy-blue"), QStringLiteral("classic-98"),
    QStringLiteral("luna"), QStringLiteral("aero-bubble"), QStringLiteral("sky-gadget"), QStringLiteral("swiss"),
    QStringLiteral("lyrics-card"), QStringLiteral("subtitle-strip"), QStringLiteral("edge-ticker"), QStringLiteral("living-cover"),
    QStringLiteral("square-widget"), QStringLiteral("frosted-glass"), QStringLiteral("tiny-pill"), QStringLiteral("bare-text"),
};

// The built-in players of 1.4 and before, and what comes closest today: whoever used or starred
// one finds the new one in its place.
const QHash<QString, QString> kSuccessors = {
    {"aero-bubble", "tuner"}, {"album-card", "sleeve"}, {"aurora", "dusk"}, {"bare-text", "bar"},
    {"bass-orb", "vu"}, {"blueprint", "turntable"}, {"bubblegum", "cover"}, {"bus-sign", "teletext"},
    {"calculator", "lcd"}, {"chrome-y2k", "tuner"}, {"classic-98", "window"}, {"clean-card", "review"},
    {"cyber-glitch", "teletext"}, {"daylight", "bar"}, {"departures", "clock"}, {"edge-ticker", "spine"},
    {"fluffy-cloud", "window-cat"}, {"folio", "review"}, {"frosted-glass", "bar"}, {"glossy-blue", "tuner"},
    {"glossy-green", "card"}, {"herbarium", "museum"}, {"jelly", "card"}, {"karaoke-tv", "subtitle"},
    {"kitty-window", "window-cat"}, {"lava-lamp", "ocean"}, {"living-cover", "card"}, {"lofi-cafe", "dusk"},
    {"luna", "window"}, {"lyric-notebook", "lyric-sheet"}, {"lyrics-card", "lyric-sheet"}, {"matcha", "museum"},
    {"matinee", "chat-noir"}, {"midnight", "dusk"}, {"neco-says", "chat-noir"}, {"neon-alley", "dusk"},
    {"neon-hud", "vu"}, {"night-drive", "dusk"}, {"night-shift", "bar"}, {"pixel-retro", "dusk"},
    {"pocket-mp3", "lcd"}, {"polaroid", "cover"}, {"prism", "card"}, {"pulse", "vu"},
    {"retro-radio", "tuner"}, {"rgb-gamer", "controls"}, {"sakura", "window-cat"}, {"school-binder", "lyric-sheet"},
    {"sky-gadget", "ocean"}, {"square-widget", "cover"}, {"strawberry-milk", "cover"}, {"subtitle-strip", "subtitle"},
    {"swiss", "poster"}, {"synthwave", "ocean"}, {"terminal", "lcd"}, {"tiny-pill", "bar"},
    {"vinyl-deck", "turntable"}, {"webcore", "window"},
};

// Names and descriptions of the built-in templates, marked for translation (lupdate reads these;
// listSkins() translates them at run time through the "Templates" context).
[[maybe_unused]] const char *const kTemplateStrings[] = {
    QT_TRANSLATE_NOOP("Templates", "Gumball Machine"),
    QT_TRANSLATE_NOOP("Templates", "A gumball machine: the album art is the prize gumball, the others jiggle with the music, and the coin knob plays and pauses."),
    QT_TRANSLATE_NOOP("Templates", "Matinee"),
    QT_TRANSLATE_NOOP("Templates", "Gold fans frame the song on a theater stage."),
    QT_TRANSLATE_NOOP("Templates", "Fluffy Cloud"),
    QT_TRANSLATE_NOOP("Templates", "A pink cloud with a kitty wagging its tail on top. Click the kitty to pause."),
    QT_TRANSLATE_NOOP("Templates", "Cassette"),
    QT_TRANSLATE_NOOP("Templates", "A mixtape with a handwritten label: the reels turn and the tape travels from the left reel to the right one as the song plays."),
    QT_TRANSLATE_NOOP("Templates", "Herbarium"),
    QT_TRANSLATE_NOOP("Templates", "Paper leaves surround a rising sun."),
    QT_TRANSLATE_NOOP("Templates", "Aurora"),
    QT_TRANSLATE_NOOP("Templates", "Northern lights dance over the hills to the music. The lit window of the little cabin plays and pauses."),
    QT_TRANSLATE_NOOP("Templates", "Daylight"),
    QT_TRANSLATE_NOOP("Templates", "A small white card. Hover for the skip buttons."),
    QT_TRANSLATE_NOOP("Templates", "Neon HUD"),
    QT_TRANSLATE_NOOP("Templates", "A sci-fi panel with a spinning neon border that glows with the bass."),
    QT_TRANSLATE_NOOP("Templates", "Receipt"),
    QT_TRANSLATE_NOOP("Templates", "A till receipt for the song that's playing: the shop is your music app, the barcode prints to the beat and a pink stamp says it's paid."),
    QT_TRANSLATE_NOOP("Templates", "Fortune Strip"),
    QT_TRANSLATE_NOOP("Templates", "A paper fortune under cherry blossoms. The cover is its red seal."),
    QT_TRANSLATE_NOOP("Templates", "Pocket Calculator"),
    QT_TRANSLATE_NOOP("Templates", "The display counts down. Use the plus and minus keys for volume."),
    QT_TRANSLATE_NOOP("Templates", "Highway Exit"),
    QT_TRANSLATE_NOOP("Templates", "An exit sign over the highway at night: the song is the destination, its length the exit number and the time left the distance. The arrow takes the exit to the next song."),
    QT_TRANSLATE_NOOP("Templates", "Neco Says"),
    QT_TRANSLATE_NOOP("Templates", "Neco sings along in a comic panel: the line being sung types itself into a speech bubble over its head, it bobs its head on the beat and the song's name is in the caption box. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Blueprint"),
    QT_TRANSLATE_NOOP("Templates", "A record drawn to scale on a blue grid."),
    QT_TRANSLATE_NOOP("Templates", "Night Building"),
    QT_TRANSLATE_NOOP("Templates", "An apartment block late at night: its windows light up floor by floor with the music, the album art hangs in the top-floor window, the song is on the door plaque and the door plays and pauses."),
    QT_TRANSLATE_NOOP("Templates", "Folio"),
    QT_TRANSLATE_NOOP("Templates", "The song is the headline of a daily music column."),
    QT_TRANSLATE_NOOP("Templates", "School Binder"),
    QT_TRANSLATE_NOOP("Templates", "A see-through blue ring binder from the mid-2000s: the album art is a sticker, the song is handwritten on the insert card, stickers all over and a ruler that a pink pen marks as the song plays."),
    QT_TRANSLATE_NOOP("Templates", "Lava Lamp"),
    QT_TRANSLATE_NOOP("Templates", "A lava lamp: warm wax drifts and swells with the music in a tapered glass, the album art floats up through it, and the song is on its gold base."),
    QT_TRANSLATE_NOOP("Templates", "Seven-Inch Single"),
    QT_TRANSLATE_NOOP("Templates", "A kraft paper sleeve with the record half out of it: the album art is the label, spinning at 45, and the yellow adapter in its middle plays and pauses."),
    QT_TRANSLATE_NOOP("Templates", "Night Shift"),
    QT_TRANSLATE_NOOP("Templates", "One dark strip. Hover for the skip buttons."),
    QT_TRANSLATE_NOOP("Templates", "Instant Photo"),
    QT_TRANSLATE_NOOP("Templates", "An instant photo of the album, the song written under it in marker. Hover the photo for the controls."),
    QT_TRANSLATE_NOOP("Templates", "Neon Alley"),
    QT_TRANSLATE_NOOP("Templates", "A street of neon signs on a warm night, and the song hung among them as one more sign, glowing pink."),
    QT_TRANSLATE_NOOP("Templates", "Retro Radio"),
    QT_TRANSLATE_NOOP("Templates", "A 50s tabletop radio: the speaker grille dances, the dial needle tunes through the song."),
    QT_TRANSLATE_NOOP("Templates", "Jelly"),
    QT_TRANSLATE_NOOP("Templates", "A layered jelly on a plate: lemon, lime and strawberry. It wobbles with the bass, and the album art is the cherry on top."),
    QT_TRANSLATE_NOOP("Templates", "Tea Tin"),
    QT_TRANSLATE_NOOP("Templates", "A tin of matcha with a paper label. A gold line runs along the lid as the song plays."),
    QT_TRANSLATE_NOOP("Templates", "Pocket MP3"),
    QT_TRANSLATE_NOOP("Templates", "A candy-blue flash MP3 player from 2005: a backlit pixel screen and a cross-shaped pad, volume up and down, skipping left and right. Drag the edge to scale it."),
    QT_TRANSLATE_NOOP("Templates", "Porthole"),
    QT_TRANSLATE_NOOP("Templates", "The sea at dusk through a riveted brass porthole: bubbles rise past the glass, the waterline fills in as the song plays, and the album art hangs beside it in a life ring."),
    QT_TRANSLATE_NOOP("Templates", "Notebook Lyric Sheet"),
    QT_TRANSLATE_NOOP("Templates", "The lyrics copied into a school notebook: handwritten on the ruled lines, the line being sung gets a pink highlighter stroke as it is sung, the album art is a photo taped in the corner and the controls are doodled in the margin. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Karaoke TV"),
    QT_TRANSLATE_NOOP("Templates", "A little karaoke TV: the lyrics run along the bottom of the picture in white with a thick blue edge and fill in yellow as they are sung, the song's name opens each song like a title card, and the side keys change the channel. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Bus Destination Sign"),
    QT_TRANSLATE_NOOP("Templates", "The amber dot-matrix sign over a bus windscreen: the line being sung is the destination, flipping over to the next one like the board's dots, and the song and the artist run along the small row below. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Departures"),
    QT_TRANSLATE_NOOP("Templates", "The station board flips to the next song."),
    QT_TRANSLATE_NOOP("Templates", "Synthwave"),
    QT_TRANSLATE_NOOP("Templates", "An 80s sunset: the album art is the sliced sun, setting behind a glowing grid under a magenta sky."),
    QT_TRANSLATE_NOOP("Templates", "Milk Carton"),
    QT_TRANSLATE_NOOP("Templates", "A carton of strawberry milk: the album art is the picture on the front, the song is printed under it and the pink milk rises in the window on its side as the song plays."),
    QT_TRANSLATE_NOOP("Templates", "Soda Can"),
    QT_TRANSLATE_NOOP("Templates", "A lime soda can that fizzes on the beat. Click the tab to pause."),
    QT_TRANSLATE_NOOP("Templates", "Kitty Window"),
    QT_TRANSLATE_NOOP("Templates", "A kitty sits on the windowsill while the album plays outside. The sill fills up as the song goes."),
    QT_TRANSLATE_NOOP("Templates", "Lofi Café"),
    QT_TRANSLATE_NOOP("Templates", "A paper ticket in coffee tones: a coffee ring on it fills in as the song plays, and a café cat keeps you company."),
    QT_TRANSLATE_NOOP("Templates", "Woofer"),
    QT_TRANSLATE_NOOP("Templates", "A speaker cabinet from the front: the cone pumps with the bass, the album art is its dust cap and the power light blinks on the beat."),
    QT_TRANSLATE_NOOP("Templates", "Keycaps"),
    QT_TRANSLATE_NOOP("Templates", "A corner of a mechanical keyboard: the controls are keycaps with the RGB backlight dancing under them, the spacebar plays and carries the title and the knob is the volume."),
    QT_TRANSLATE_NOOP("Templates", "Terminal"),
    QT_TRANSLATE_NOOP("Templates", "A system-info readout for the song: Neco in ASCII art, the title, artist, album and time beside it. [_] [≡] [x] shrink, open the menu and hide."),
    QT_TRANSLATE_NOOP("Templates", "Pixel Retro"),
    QT_TRANSLATE_NOOP("Templates", "An old role-playing game's text box: the album art is the portrait, the title types itself out, hearts fill up as the song plays and the blinking arrow skips ahead."),
    QT_TRANSLATE_NOOP("Templates", "VCR Screen"),
    QT_TRANSLATE_NOOP("Templates", "The blue screen of a video recorder: PLAY in the corner, the song in big blocky letters, tracking noise that jitters with the music and a running time code."),
    QT_TRANSLATE_NOOP("Templates", "Vinyl Deck"),
    QT_TRANSLATE_NOOP("Templates", "A record player in warm wood: the album art spins as the label at 33 rpm, and the song is engraved on a metal plate."),
    QT_TRANSLATE_NOOP("Templates", "Holo Card"),
    QT_TRANSLATE_NOOP("Templates", "A holographic trading card: the foil turns slowly over its edge and its art, the song is the card's name, its length the stat in the corner and the time played the move's power."),
    QT_TRANSLATE_NOOP("Templates", "Bass Orb"),
    QT_TRANSLATE_NOOP("Templates", "A ball of molten light with the album art spinning inside: it pulses with the bass, sends out a wave on every beat and is ringed by the spectrum. Click it to pause."),
    QT_TRANSLATE_NOOP("Templates", "Chrome Y2K"),
    QT_TRANSLATE_NOOP("Templates", "Maximalist 2000s: liquid chrome with a holographic border, a CD that spins, glitter, stars and a pink speech bubble."),
    QT_TRANSLATE_NOOP("Templates", "Webcore"),
    QT_TRANSLATE_NOOP("Templates", "A personal homepage from the old web: twinkling night sky, scrolling title, a hit counter and an under-construction stripe."),
    QT_TRANSLATE_NOOP("Templates", "Car Stereo"),
    QT_TRANSLATE_NOOP("Templates", "A 2000s car stereo: gloss black, an ice-blue dot-matrix display, a big volume knob and six numbered preset keys."),
    QT_TRANSLATE_NOOP("Templates", "Beige Box Window"),
    QT_TRANSLATE_NOOP("Templates", "A late-90s desktop program in beige plastic: a model plate pressed into the top, chunky beveled keys, a mint liquid-crystal display and a status bar. Resize it freely."),
    QT_TRANSLATE_NOOP("Templates", "Glossy Desk Window"),
    QT_TRANSLATE_NOOP("Templates", "An early-2000s media window: a glossy silver-blue slab with a glass tab naming the album, the song as the selected row of a playlist, a dark screen with the art and round glass keys. Resize it freely."),
    QT_TRANSLATE_NOOP("Templates", "Aero Bubble"),
    QT_TRANSLATE_NOOP("Templates", "A glossy blue shell with a glass LCD screen and a green orb to play: pure 2000s desktop."),
    QT_TRANSLATE_NOOP("Templates", "Sky Gadget"),
    QT_TRANSLATE_NOOP("Templates", "A desktop gadget from the Aero days: the album art is the sun in a blue sky, the song's progress runs round it, and the song is on frosted glass below."),
    QT_TRANSLATE_NOOP("Templates", "Swiss"),
    QT_TRANSLATE_NOOP("Templates", "A poster grid: cool white paper, cobalt ink and the time played set huge. Resize it freely."),
    QT_TRANSLATE_NOOP("Templates", "Lyrics Card"),
    QT_TRANSLATE_NOOP("Templates", "Sing along: the lyrics of the song like a lyric sheet over its blurred album art, lighting up as they are sung. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Subtitle Strip"),
    QT_TRANSLATE_NOOP("Templates", "The lyrics as film subtitles at the bottom of your screen: white with a black edge, one line at a time, a note in the corner naming the song when it changes. Controls come with the mouse; drag the edge to widen it. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Edge Ticker"),
    QT_TRANSLATE_NOOP("Templates", "A stock ticker for the edge of your screen: the album art turns as the type wheel under the glass bell, and the line being sung is printed up the tape hanging from it. Drag the edge to scale it. Turn lyrics on in Settings → Music."),
    QT_TRANSLATE_NOOP("Templates", "Living Cover"),
    QT_TRANSLATE_NOOP("Templates", "The cover sets the colors of this resizable card."),
    QT_TRANSLATE_NOOP("Templates", "Square Widget"),
    QT_TRANSLATE_NOOP("Templates", "A home-screen style square: the art, like and volume beside it, over the art's own colors."),
    QT_TRANSLATE_NOOP("Templates", "Frosted Glass"),
    QT_TRANSLATE_NOOP("Templates", "One line of real frosted glass on KDE Plasma: the song, the time and the controls. It doesn't listen to the audio, so it barely uses any CPU."),
    QT_TRANSLATE_NOOP("Templates", "Tiny Pill"),
    QT_TRANSLATE_NOOP("Templates", "Teeny tiny: the controls only show up when the mouse comes by. Drag the edge to widen it."),
    QT_TRANSLATE_NOOP("Templates", "Bare Text"),
    QT_TRANSLATE_NOOP("Templates", "No box at all: just the song over your wallpaper. Controls appear on hover; drag the edge to widen it."),
};

// Layer names used by the built-in templates (loadSkin() shows them in the app's language).
[[maybe_unused]] const char *const kLayerNames[] = {
    QT_TRANSLATE_NOOP("Layers", "Album"),
    QT_TRANSLATE_NOOP("Layers", "Album art"),
    QT_TRANSLATE_NOOP("Layers", "Album label"),
    QT_TRANSLATE_NOOP("Layers", "Album pane"),
    QT_TRANSLATE_NOOP("Layers", "Art"),
    QT_TRANSLATE_NOOP("Layers", "Art window"),
    QT_TRANSLATE_NOOP("Layers", "Artist"),
    QT_TRANSLATE_NOOP("Layers", "Artist label"),
    QT_TRANSLATE_NOOP("Layers", "Aurora"),
    QT_TRANSLATE_NOOP("Layers", "Aurora veil"),
    QT_TRANSLATE_NOOP("Layers", "Back 10 seconds"),
    QT_TRANSLATE_NOOP("Layers", "Back 10 seconds key"),
    QT_TRANSLATE_NOOP("Layers", "Back 10 seconds top"),
    QT_TRANSLATE_NOOP("Layers", "Background spectrum"),
    QT_TRANSLATE_NOOP("Layers", "Backlight"),
    QT_TRANSLATE_NOOP("Layers", "Badge"),
    QT_TRANSLATE_NOOP("Layers", "Badge text"),
    QT_TRANSLATE_NOOP("Layers", "Band"),
    QT_TRANSLATE_NOOP("Layers", "Barcode"),
    QT_TRANSLATE_NOOP("Layers", "Base"),
    QT_TRANSLATE_NOOP("Layers", "Basket"),
    QT_TRANSLATE_NOOP("Layers", "Bezel"),
    QT_TRANSLATE_NOOP("Layers", "Big star"),
    QT_TRANSLATE_NOOP("Layers", "Blossoms"),
    QT_TRANSLATE_NOOP("Layers", "Board"),
    QT_TRANSLATE_NOOP("Layers", "Body"),
    QT_TRANSLATE_NOOP("Layers", "Bolt"),
    QT_TRANSLATE_NOOP("Layers", "Border"),
    QT_TRANSLATE_NOOP("Layers", "Bottom band"),
    QT_TRANSLATE_NOOP("Layers", "Bottom rim"),
    QT_TRANSLATE_NOOP("Layers", "Bow"),
    QT_TRANSLATE_NOOP("Layers", "Bubbles"),
    QT_TRANSLATE_NOOP("Layers", "Building"),
    QT_TRANSLATE_NOOP("Layers", "CD slot"),
    QT_TRANSLATE_NOOP("Layers", "Cabin"),
    QT_TRANSLATE_NOOP("Layers", "Cabinet"),
    QT_TRANSLATE_NOOP("Layers", "Café cat"),
    QT_TRANSLATE_NOOP("Layers", "Can"),
    QT_TRANSLATE_NOOP("Layers", "Cap"),
    QT_TRANSLATE_NOOP("Layers", "Capstan hole"),
    QT_TRANSLATE_NOOP("Layers", "Caption"),
    QT_TRANSLATE_NOOP("Layers", "Caption box"),
    QT_TRANSLATE_NOOP("Layers", "Card"),
    QT_TRANSLATE_NOOP("Layers", "Card lines"),
    QT_TRANSLATE_NOOP("Layers", "Case"),
    QT_TRANSLATE_NOOP("Layers", "Cassette"),
    QT_TRANSLATE_NOOP("Layers", "Channel down"),
    QT_TRANSLATE_NOOP("Layers", "Channel up"),
    QT_TRANSLATE_NOOP("Layers", "Cherry"),
    QT_TRANSLATE_NOOP("Layers", "Chrome"),
    QT_TRANSLATE_NOOP("Layers", "Clock"),
    QT_TRANSLATE_NOOP("Layers", "Clock window"),
    QT_TRANSLATE_NOOP("Layers", "Close"),
    QT_TRANSLATE_NOOP("Layers", "Cloud"),
    QT_TRANSLATE_NOOP("Layers", "Coffee ring"),
    QT_TRANSLATE_NOOP("Layers", "Collar"),
    QT_TRANSLATE_NOOP("Layers", "Collar tag"),
    QT_TRANSLATE_NOOP("Layers", "Cone"),
    QT_TRANSLATE_NOOP("Layers", "Construction"),
    QT_TRANSLATE_NOOP("Layers", "Corona"),
    QT_TRANSLATE_NOOP("Layers", "Count"),
    QT_TRANSLATE_NOOP("Layers", "Count ghost"),
    QT_TRANSLATE_NOOP("Layers", "Counter"),
    QT_TRANSLATE_NOOP("Layers", "Counter window"),
    QT_TRANSLATE_NOOP("Layers", "Cover"),
    QT_TRANSLATE_NOOP("Layers", "Crease"),
    QT_TRANSLATE_NOOP("Layers", "Curb"),
    QT_TRANSLATE_NOOP("Layers", "Cursor"),
    QT_TRANSLATE_NOOP("Layers", "Curtain rod"),
    QT_TRANSLATE_NOOP("Layers", "Date"),
    QT_TRANSLATE_NOOP("Layers", "Destination"),
    QT_TRANSLATE_NOOP("Layers", "Dial"),
    QT_TRANSLATE_NOOP("Layers", "Display"),
    QT_TRANSLATE_NOOP("Layers", "Distance"),
    QT_TRANSLATE_NOOP("Layers", "Doodle ring"),
    QT_TRANSLATE_NOOP("Layers", "Door"),
    QT_TRANSLATE_NOOP("Layers", "Drop"),
    QT_TRANSLATE_NOOP("Layers", "Dust cap"),
    QT_TRANSLATE_NOOP("Layers", "Exit number"),
    QT_TRANSLATE_NOOP("Layers", "Faceplate"),
    QT_TRANSLATE_NOOP("Layers", "Fin"),
    QT_TRANSLATE_NOOP("Layers", "Fizz"),
    QT_TRANSLATE_NOOP("Layers", "Flutes"),
    QT_TRANSLATE_NOOP("Layers", "Fold"),
    QT_TRANSLATE_NOOP("Layers", "Foot band"),
    QT_TRANSLATE_NOOP("Layers", "Forward 10 seconds"),
    QT_TRANSLATE_NOOP("Layers", "Forward 10 seconds key"),
    QT_TRANSLATE_NOOP("Layers", "Forward 10 seconds top"),
    QT_TRANSLATE_NOOP("Layers", "Front"),
    QT_TRANSLATE_NOOP("Layers", "Frosted strip"),
    QT_TRANSLATE_NOOP("Layers", "Gable end"),
    QT_TRANSLATE_NOOP("Layers", "Gadget"),
    QT_TRANSLATE_NOOP("Layers", "Gantry"),
    QT_TRANSLATE_NOOP("Layers", "Gingham"),
    QT_TRANSLATE_NOOP("Layers", "Gingham across"),
    QT_TRANSLATE_NOOP("Layers", "Glare"),
    QT_TRANSLATE_NOOP("Layers", "Glass"),
    QT_TRANSLATE_NOOP("Layers", "Glass bell"),
    QT_TRANSLATE_NOOP("Layers", "Glitter"),
    QT_TRANSLATE_NOOP("Layers", "Grid"),
    QT_TRANSLATE_NOOP("Layers", "Grille"),
    QT_TRANSLATE_NOOP("Layers", "Grip"),
    QT_TRANSLATE_NOOP("Layers", "Groove"),
    QT_TRANSLATE_NOOP("Layers", "Grooves"),
    QT_TRANSLATE_NOOP("Layers", "Grooves 2"),
    QT_TRANSLATE_NOOP("Layers", "Ground"),
    QT_TRANSLATE_NOOP("Layers", "Guestbook"),
    QT_TRANSLATE_NOOP("Layers", "Gumball"),
    QT_TRANSLATE_NOOP("Layers", "Head"),
    QT_TRANSLATE_NOOP("Layers", "Header"),
    QT_TRANSLATE_NOOP("Layers", "Heart"),
    QT_TRANSLATE_NOOP("Layers", "Heart cutouts"),
    QT_TRANSLATE_NOOP("Layers", "Hearts"),
    QT_TRANSLATE_NOOP("Layers", "Hills"),
    QT_TRANSLATE_NOOP("Layers", "Holo art"),
    QT_TRANSLATE_NOOP("Layers", "Holo aura"),
    QT_TRANSLATE_NOOP("Layers", "Holo screen"),
    QT_TRANSLATE_NOOP("Layers", "Horizon"),
    QT_TRANSLATE_NOOP("Layers", "Housing"),
    QT_TRANSLATE_NOOP("Layers", "Hover veil"),
    QT_TRANSLATE_NOOP("Layers", "Hull"),
    QT_TRANSLATE_NOOP("Layers", "Icon"),
    QT_TRANSLATE_NOOP("Layers", "Icon hole"),
    QT_TRANSLATE_NOOP("Layers", "Inner edge"),
    QT_TRANSLATE_NOOP("Layers", "Inner ring"),
    QT_TRANSLATE_NOOP("Layers", "Insert card"),
    QT_TRANSLATE_NOOP("Layers", "Inside the sleeve"),
    QT_TRANSLATE_NOOP("Layers", "Item"),
    QT_TRANSLATE_NOOP("Layers", "Kitty"),
    QT_TRANSLATE_NOOP("Layers", "LCD"),
    QT_TRANSLATE_NOOP("Layers", "Label"),
    QT_TRANSLATE_NOOP("Layers", "Lamps"),
    QT_TRANSLATE_NOOP("Layers", "Lane dashes"),
    QT_TRANSLATE_NOOP("Layers", "Lanyard loop"),
    QT_TRANSLATE_NOOP("Layers", "Lava"),
    QT_TRANSLATE_NOOP("Layers", "Leaf"),
    QT_TRANSLATE_NOOP("Layers", "Leaf vein"),
    QT_TRANSLATE_NOOP("Layers", "Leaves"),
    QT_TRANSLATE_NOOP("Layers", "Ledges"),
    QT_TRANSLATE_NOOP("Layers", "Left curtain"),
    QT_TRANSLATE_NOOP("Layers", "Left hub"),
    QT_TRANSLATE_NOOP("Layers", "Left teeth"),
    QT_TRANSLATE_NOOP("Layers", "Left wire"),
    QT_TRANSLATE_NOOP("Layers", "Lemon"),
    QT_TRANSLATE_NOOP("Layers", "Length"),
    QT_TRANSLATE_NOOP("Layers", "Level meter"),
    QT_TRANSLATE_NOOP("Layers", "Lid"),
    QT_TRANSLATE_NOOP("Layers", "Lid top"),
    QT_TRANSLATE_NOOP("Layers", "Lid well"),
    QT_TRANSLATE_NOOP("Layers", "Life ring"),
    QT_TRANSLATE_NOOP("Layers", "Light bar"),
    QT_TRANSLATE_NOOP("Layers", "Like"),
    QT_TRANSLATE_NOOP("Layers", "Like key"),
    QT_TRANSLATE_NOOP("Layers", "Like top"),
    QT_TRANSLATE_NOOP("Layers", "Lime"),
    QT_TRANSLATE_NOOP("Layers", "Lines"),
    QT_TRANSLATE_NOOP("Layers", "Little bars"),
    QT_TRANSLATE_NOOP("Layers", "Little star"),
    QT_TRANSLATE_NOOP("Layers", "Lyrics"),
    QT_TRANSLATE_NOOP("Layers", "Margin"),
    QT_TRANSLATE_NOOP("Layers", "Margin line"),
    QT_TRANSLATE_NOOP("Layers", "Menu"),
    QT_TRANSLATE_NOOP("Layers", "Milk band"),
    QT_TRANSLATE_NOOP("Layers", "Milk level"),
    QT_TRANSLATE_NOOP("Layers", "Minimize"),
    QT_TRANSLATE_NOOP("Layers", "Model plate"),
    QT_TRANSLATE_NOOP("Layers", "Moon"),
    QT_TRANSLATE_NOOP("Layers", "More"),
    QT_TRANSLATE_NOOP("Layers", "Mullion"),
    QT_TRANSLATE_NOOP("Layers", "Music cue"),
    QT_TRANSLATE_NOOP("Layers", "Name"),
    QT_TRANSLATE_NOOP("Layers", "Name plate"),
    QT_TRANSLATE_NOOP("Layers", "Name tag"),
    QT_TRANSLATE_NOOP("Layers", "Neco"),
    QT_TRANSLATE_NOOP("Layers", "Next"),
    QT_TRANSLATE_NOOP("Layers", "Next key"),
    QT_TRANSLATE_NOOP("Layers", "Next top"),
    QT_TRANSLATE_NOOP("Layers", "Night"),
    QT_TRANSLATE_NOOP("Layers", "Now playing"),
    QT_TRANSLATE_NOOP("Layers", "Old ring"),
    QT_TRANSLATE_NOOP("Layers", "On hold"),
    QT_TRANSLATE_NOOP("Layers", "Opening"),
    QT_TRANSLATE_NOOP("Layers", "Orb"),
    QT_TRANSLATE_NOOP("Layers", "Pad"),
    QT_TRANSLATE_NOOP("Layers", "Pad dimple"),
    QT_TRANSLATE_NOOP("Layers", "Page"),
    QT_TRANSLATE_NOOP("Layers", "Paid"),
    QT_TRANSLATE_NOOP("Layers", "Panel"),
    QT_TRANSLATE_NOOP("Layers", "Paper"),
    QT_TRANSLATE_NOOP("Layers", "Parapet"),
    QT_TRANSLATE_NOOP("Layers", "Path"),
    QT_TRANSLATE_NOOP("Layers", "Pause"),
    QT_TRANSLATE_NOOP("Layers", "Pause mark"),
    QT_TRANSLATE_NOOP("Layers", "Peg"),
    QT_TRANSLATE_NOOP("Layers", "Perforation"),
    QT_TRANSLATE_NOOP("Layers", "Petals"),
    QT_TRANSLATE_NOOP("Layers", "Photo"),
    QT_TRANSLATE_NOOP("Layers", "Picture"),
    QT_TRANSLATE_NOOP("Layers", "Pill"),
    QT_TRANSLATE_NOOP("Layers", "Pivot"),
    QT_TRANSLATE_NOOP("Layers", "Placemat"),
    QT_TRANSLATE_NOOP("Layers", "Plaque"),
    QT_TRANSLATE_NOOP("Layers", "Plate"),
    QT_TRANSLATE_NOOP("Layers", "Plate screw"),
    QT_TRANSLATE_NOOP("Layers", "Plate stripe"),
    QT_TRANSLATE_NOOP("Layers", "Plate well"),
    QT_TRANSLATE_NOOP("Layers", "Platter"),
    QT_TRANSLATE_NOOP("Layers", "Play"),
    QT_TRANSLATE_NOOP("Layers", "Play / pause"),
    QT_TRANSLATE_NOOP("Layers", "Play mark"),
    QT_TRANSLATE_NOOP("Layers", "Played"),
    QT_TRANSLATE_NOOP("Layers", "Played label"),
    QT_TRANSLATE_NOOP("Layers", "Playlist"),
    QT_TRANSLATE_NOOP("Layers", "Plinth"),
    QT_TRANSLATE_NOOP("Layers", "Porthole"),
    QT_TRANSLATE_NOOP("Layers", "Portrait"),
    QT_TRANSLATE_NOOP("Layers", "Post"),
    QT_TRANSLATE_NOOP("Layers", "Power"),
    QT_TRANSLATE_NOOP("Layers", "Power key"),
    QT_TRANSLATE_NOOP("Layers", "Power light"),
    QT_TRANSLATE_NOOP("Layers", "Preset number"),
    QT_TRANSLATE_NOOP("Layers", "Previous"),
    QT_TRANSLATE_NOOP("Layers", "Previous key"),
    QT_TRANSLATE_NOOP("Layers", "Previous top"),
    QT_TRANSLATE_NOOP("Layers", "Price"),
    QT_TRANSLATE_NOOP("Layers", "Price sticker"),
    QT_TRANSLATE_NOOP("Layers", "Printed rule"),
    QT_TRANSLATE_NOOP("Layers", "Prize gumball"),
    QT_TRANSLATE_NOOP("Layers", "Progress"),
    QT_TRANSLATE_NOOP("Layers", "Prompt"),
    QT_TRANSLATE_NOOP("Layers", "Rarity"),
    QT_TRANSLATE_NOOP("Layers", "Rays"),
    QT_TRANSLATE_NOOP("Layers", "Record"),
    QT_TRANSLATE_NOOP("Layers", "Record label"),
    QT_TRANSLATE_NOOP("Layers", "Red bands"),
    QT_TRANSLATE_NOOP("Layers", "Red line"),
    QT_TRANSLATE_NOOP("Layers", "Repeat"),
    QT_TRANSLATE_NOOP("Layers", "Repeat key"),
    QT_TRANSLATE_NOOP("Layers", "Repeat top"),
    QT_TRANSLATE_NOOP("Layers", "Ridge"),
    QT_TRANSLATE_NOOP("Layers", "Ridge 2"),
    QT_TRANSLATE_NOOP("Layers", "Right curtain"),
    QT_TRANSLATE_NOOP("Layers", "Right hub"),
    QT_TRANSLATE_NOOP("Layers", "Right teeth"),
    QT_TRANSLATE_NOOP("Layers", "Right wire"),
    QT_TRANSLATE_NOOP("Layers", "Rim"),
    QT_TRANSLATE_NOOP("Layers", "Ring"),
    QT_TRANSLATE_NOOP("Layers", "Rivet"),
    QT_TRANSLATE_NOOP("Layers", "Road"),
    QT_TRANSLATE_NOOP("Layers", "Roof"),
    QT_TRANSLATE_NOOP("Layers", "Rope"),
    QT_TRANSLATE_NOOP("Layers", "Row stripe"),
    QT_TRANSLATE_NOOP("Layers", "Rule"),
    QT_TRANSLATE_NOOP("Layers", "Rule 2"),
    QT_TRANSLATE_NOOP("Layers", "Ruled lines"),
    QT_TRANSLATE_NOOP("Layers", "Ruler"),
    QT_TRANSLATE_NOOP("Layers", "Ruler marks"),
    QT_TRANSLATE_NOOP("Layers", "Scan lines"),
    QT_TRANSLATE_NOOP("Layers", "Scanlines"),
    QT_TRANSLATE_NOOP("Layers", "Screen"),
    QT_TRANSLATE_NOOP("Layers", "Screw"),
    QT_TRANSLATE_NOOP("Layers", "Sea"),
    QT_TRANSLATE_NOOP("Layers", "Seal"),
    QT_TRANSLATE_NOOP("Layers", "Seam"),
    QT_TRANSLATE_NOOP("Layers", "Seams"),
    QT_TRANSLATE_NOOP("Layers", "Seek"),
    QT_TRANSLATE_NOOP("Layers", "Selected row"),
    QT_TRANSLATE_NOOP("Layers", "Shadow"),
    QT_TRANSLATE_NOOP("Layers", "Shell"),
    QT_TRANSLATE_NOOP("Layers", "Shimmer"),
    QT_TRANSLATE_NOOP("Layers", "Shine"),
    QT_TRANSLATE_NOOP("Layers", "Shop"),
    QT_TRANSLATE_NOOP("Layers", "Shoulder line"),
    QT_TRANSLATE_NOOP("Layers", "Shuffle"),
    QT_TRANSLATE_NOOP("Layers", "Shuffle key"),
    QT_TRANSLATE_NOOP("Layers", "Shuffle top"),
    QT_TRANSLATE_NOOP("Layers", "Side"),
    QT_TRANSLATE_NOOP("Layers", "Sign"),
    QT_TRANSLATE_NOOP("Layers", "Sign board"),
    QT_TRANSLATE_NOOP("Layers", "Sign tube"),
    QT_TRANSLATE_NOOP("Layers", "Sill"),
    QT_TRANSLATE_NOOP("Layers", "Singer"),
    QT_TRANSLATE_NOOP("Layers", "Sky"),
    QT_TRANSLATE_NOOP("Layers", "Sleeve"),
    QT_TRANSLATE_NOOP("Layers", "Slot"),
    QT_TRANSLATE_NOOP("Layers", "Small sign"),
    QT_TRANSLATE_NOOP("Layers", "Song"),
    QT_TRANSLATE_NOOP("Layers", "Song name"),
    QT_TRANSLATE_NOOP("Layers", "Spacebar key"),
    QT_TRANSLATE_NOOP("Layers", "Spacebar top"),
    QT_TRANSLATE_NOOP("Layers", "Sparkle"),
    QT_TRANSLATE_NOOP("Layers", "Speaker"),
    QT_TRANSLATE_NOOP("Layers", "Spectrum"),
    QT_TRANSLATE_NOOP("Layers", "Speech bubble"),
    QT_TRANSLATE_NOOP("Layers", "Speed"),
    QT_TRANSLATE_NOOP("Layers", "Spine"),
    QT_TRANSLATE_NOOP("Layers", "Sprig"),
    QT_TRANSLATE_NOOP("Layers", "Stamp"),
    QT_TRANSLATE_NOOP("Layers", "Star"),
    QT_TRANSLATE_NOOP("Layers", "Stars"),
    QT_TRANSLATE_NOOP("Layers", "Stat"),
    QT_TRANSLATE_NOOP("Layers", "Stat note"),
    QT_TRANSLATE_NOOP("Layers", "Status"),
    QT_TRANSLATE_NOOP("Layers", "Status pane"),
    QT_TRANSLATE_NOOP("Layers", "Stem"),
    QT_TRANSLATE_NOOP("Layers", "Sticker"),
    QT_TRANSLATE_NOOP("Layers", "Straw"),
    QT_TRANSLATE_NOOP("Layers", "Straw stripes"),
    QT_TRANSLATE_NOOP("Layers", "Strawberry"),
    QT_TRANSLATE_NOOP("Layers", "Street"),
    QT_TRANSLATE_NOOP("Layers", "String"),
    QT_TRANSLATE_NOOP("Layers", "Stripes"),
    QT_TRANSLATE_NOOP("Layers", "Subtitle"),
    QT_TRANSLATE_NOOP("Layers", "Sun"),
    QT_TRANSLATE_NOOP("Layers", "Sun path"),
    QT_TRANSLATE_NOOP("Layers", "Sun slices"),
    QT_TRANSLATE_NOOP("Layers", "Sun warmth"),
    QT_TRANSLATE_NOOP("Layers", "Surround"),
    QT_TRANSLATE_NOOP("Layers", "Tab"),
    QT_TRANSLATE_NOOP("Layers", "Tail"),
    QT_TRANSLATE_NOOP("Layers", "Tape"),
    QT_TRANSLATE_NOOP("Layers", "Tape 2"),
    QT_TRANSLATE_NOOP("Layers", "Tape left"),
    QT_TRANSLATE_NOOP("Layers", "Tape right"),
    QT_TRANSLATE_NOOP("Layers", "Tape window"),
    QT_TRANSLATE_NOOP("Layers", "Text box"),
    QT_TRANSLATE_NOOP("Layers", "Thanks"),
    QT_TRANSLATE_NOOP("Layers", "Ticker tape"),
    QT_TRANSLATE_NOOP("Layers", "Ticket"),
    QT_TRANSLATE_NOOP("Layers", "Time"),
    QT_TRANSLATE_NOOP("Layers", "Time ghost"),
    QT_TRANSLATE_NOOP("Layers", "Time label"),
    QT_TRANSLATE_NOOP("Layers", "Tin"),
    QT_TRANSLATE_NOOP("Layers", "Title"),
    QT_TRANSLATE_NOOP("Layers", "Title bar"),
    QT_TRANSLATE_NOOP("Layers", "Title label"),
    QT_TRANSLATE_NOOP("Layers", "Tonearm"),
    QT_TRANSLATE_NOOP("Layers", "Top band"),
    QT_TRANSLATE_NOOP("Layers", "Top window"),
    QT_TRANSLATE_NOOP("Layers", "Total"),
    QT_TRANSLATE_NOOP("Layers", "Total label"),
    QT_TRANSLATE_NOOP("Layers", "Tracking noise"),
    QT_TRANSLATE_NOOP("Layers", "Transom"),
    QT_TRANSLATE_NOOP("Layers", "Tuning needle"),
    QT_TRANSLATE_NOOP("Layers", "Type"),
    QT_TRANSLATE_NOOP("Layers", "Type line"),
    QT_TRANSLATE_NOOP("Layers", "Type wheel"),
    QT_TRANSLATE_NOOP("Layers", "Underline"),
    QT_TRANSLATE_NOOP("Layers", "View"),
    QT_TRANSLATE_NOOP("Layers", "Visitor"),
    QT_TRANSLATE_NOOP("Layers", "Volume"),
    QT_TRANSLATE_NOOP("Layers", "Volume down"),
    QT_TRANSLATE_NOOP("Layers", "Volume knob"),
    QT_TRANSLATE_NOOP("Layers", "Volume up"),
    QT_TRANSLATE_NOOP("Layers", "Wall"),
    QT_TRANSLATE_NOOP("Layers", "Water tank"),
    QT_TRANSLATE_NOOP("Layers", "Waterline"),
    QT_TRANSLATE_NOOP("Layers", "Wax pool"),
    QT_TRANSLATE_NOOP("Layers", "Widget"),
    QT_TRANSLATE_NOOP("Layers", "Window"),
    QT_TRANSLATE_NOOP("Layers", "Window frame"),
    QT_TRANSLATE_NOOP("Layers", "Windows"),
    QT_TRANSLATE_NOOP("Layers", "Words"),
};


const QStringList kFontMimes = {
    QStringLiteral("application/x-font-ttf"), QStringLiteral("application/x-font-otf"),
    QStringLiteral("application/vnd.ms-opentype"), QStringLiteral("application/font-sfnt"),
    QStringLiteral("application/font-woff"),
};

bool isAllowedAssetMime(const QString &mime)
{
    return mime.startsWith(QStringLiteral("image/")) || mime.startsWith(QStringLiteral("font/")) || kFontMimes.contains(mime);
}

QString slug(const QString &s)
{
    QString out = s.normalized(QString::NormalizationForm_KD).toLower();
    out.remove(QRegularExpression(QStringLiteral("[^a-z0-9\\s-]")));
    out = out.simplified().replace(QLatin1Char(' '), QLatin1Char('-'));
    out.replace(QRegularExpression(QStringLiteral("-{2,}")), QStringLiteral("-"));
    out = out.left(40);
    while (out.startsWith(QLatin1Char('-')))
        out.remove(0, 1);
    while (out.endsWith(QLatin1Char('-')))
        out.chop(1);
    return out.isEmpty() ? QStringLiteral("player") : out;
}

QString extensionForMime(const QString &mime)
{
    if (mime == QLatin1String("image/jpeg"))
        return QStringLiteral("jpg");
    if (mime == QLatin1String("image/svg+xml"))
        return QStringLiteral("svg");
    if (mime == QLatin1String("application/vnd.ms-opentype") || mime == QLatin1String("application/x-font-otf") || mime == QLatin1String("font/otf"))
        return QStringLiteral("otf");
    if (mime == QLatin1String("application/font-sfnt") || mime == QLatin1String("application/x-font-ttf") || mime == QLatin1String("font/sfnt"))
        return QStringLiteral("ttf");
    if (mime == QLatin1String("application/font-woff"))
        return QStringLiteral("woff");
    QString ext = mime.section(QLatin1Char('/'), 1).section(QLatin1Char('+'), 0, 0);
    ext.remove(QRegularExpression(QStringLiteral("[^a-z0-9]")));
    return ext.isEmpty() ? QStringLiteral("bin") : ext;
}

// Safe range of every number inside an element's props (per type), fx, react, anim and follow. They
// cover the editor's limits in qml/engine/Schema.js (tst_qml checks that each editor field has
// one here that is at least as wide) and are looser where it costs nothing or a template needs it
// (pill frames use radius 9999, the midnight stars drift at speed 4). Where a number decides how
// many things get drawn or how big a texture is, the range is what keeps the player from
// eating all the memory: a skin is something people send to each other.
using Ranges = QHash<QString, std::pair<double, double>>;
const QHash<QString, Ranges> &numberRanges()
{
    static const QHash<QString, Ranges> ranges = {
        {QStringLiteral("frame"), {
            {QStringLiteral("radius"), {0, 10000}}, {QStringLiteral("exponent"), {2, 40}}, {QStringLiteral("bump"), {2, 400}},
            {QStringLiteral("sides"), {3, 64}}, {QStringLiteral("inner"), {0.01, 1}}, {QStringLiteral("morphSeconds"), {0.5, 120}},
            {QStringLiteral("wobble"), {0, 2}}, {QStringLiteral("angle"), {-3600, 3600}}, {QStringLiteral("spin"), {0, 600}},
            {QStringLiteral("fillBlur"), {0, 1}}, {QStringLiteral("fillDim"), {0, 1}}, {QStringLiteral("strokeWidth"), {0, 200}},
            {QStringLiteral("strokeSpin"), {0.1, 600}}, {QStringLiteral("dashSpeed"), {0, 50}},
            {QStringLiteral("dashLength"), {0.5, 400}}, {QStringLiteral("dashGap"), {0.5, 400}},
            {QStringLiteral("gloss"), {0, 1}}, {QStringLiteral("glossSize"), {0.05, 1}}, {QStringLiteral("bevel"), {0, 1}},
            {QStringLiteral("bevelSize"), {0, 400}}, {QStringLiteral("innerGlow"), {0, 1}}}},
        {QStringLiteral("cover"), {
            {QStringLiteral("radius"), {0, 10000}}, {QStringLiteral("transitionTime"), {0, 10000}}, {QStringLiteral("gloss"), {0, 1}},
            {QStringLiteral("spinSeconds"), {0.2, 600}}, {QStringLiteral("holeSize"), {0, 1}}, {QStringLiteral("borderWidth"), {0, 400}},
            {QStringLiteral("cell"), {1, 400}}, {QStringLiteral("angle"), {-3600, 3600}}, {QStringLiteral("contrast"), {0, 10}},
            {QStringLiteral("levels"), {2, 64}}}},
        {QStringLiteral("text"), {
            {QStringLiteral("size"), {1, 400}}, {QStringLiteral("minSize"), {1, 400}}, {QStringLiteral("spacing"), {-50, 200}},
            {QStringLiteral("lineHeight"), {0.3, 5}}, {QStringLiteral("transitionTime"), {0, 10000}}}},
        {QStringLiteral("progress"), {{QStringLiteral("thickness"), {0.5, 200}}, {QStringLiteral("knobSize"), {0, 10}}}},
        {QStringLiteral("button"), {
            {QStringLiteral("iconScale"), {0, 3}}, {QStringLiteral("radius"), {0, 0.5}}, {QStringLiteral("gloss"), {0, 1}},
            {QStringLiteral("bevel"), {0, 1}}}},
        {QStringLiteral("visualizer"), {
            {QStringLiteral("bands"), {1, 128}}, {QStringLiteral("gap"), {0, 0.95}}, {QStringLiteral("roundness"), {0, 1}},
            {QStringLiteral("lineWidth"), {0.1, 50}}, {QStringLiteral("innerRadius"), {0, 1}}, {QStringLiteral("gain"), {0, 10}}}},
        {QStringLiteral("orb"), {
            {QStringLiteral("pulse"), {0, 2}}, {QStringLiteral("rippleSize"), {1, 6}}, {QStringLiteral("rippleWidth"), {0, 50}},
            {QStringLiteral("coverSize"), {0, 1}}}},
        {QStringLiteral("sticker"), {
            {QStringLiteral("slice"), {0, 4000}}, {QStringLiteral("gifSpeed"), {0.01, 20}}, {QStringLiteral("speed"), {0.05, 20}},
            {QStringLiteral("chromaTolerance"), {0, 1}}, {QStringLiteral("hue"), {-360, 360}}, {QStringLiteral("saturation"), {0, 4}},
            {QStringLiteral("brightness"), {-1, 1}},
            {QStringLiteral("tileHeight"), {0, 4000}}, {QStringLiteral("scrollX"), {-4000, 4000}}, {QStringLiteral("scrollY"), {-4000, 4000}},
            {QStringLiteral("cell"), {1, 400}}, {QStringLiteral("angle"), {-3600, 3600}}, {QStringLiteral("contrast"), {0, 10}},
            {QStringLiteral("levels"), {2, 64}}}},
        {QStringLiteral("particles"), {
            {QStringLiteral("rate"), {0, 120}}, {QStringLiteral("size"), {1, 200}}, {QStringLiteral("speed"), {1, 1000}},
            {QStringLiteral("burstCount"), {0, 60}}}},
        {QStringLiteral("html"), {{QStringLiteral("zoom"), {0.1, 10}}}},
        {QStringLiteral("liquid"), {
            {QStringLiteral("blobs"), {1, 8}}, {QStringLiteral("size"), {0.1, 5}}, {QStringLiteral("speed"), {0, 10}},
            {QStringLiteral("react"), {0, 3}}, {QStringLiteral("outlineWidth"), {0, 1}}}},
        {QStringLiteral("volume"), {
            {QStringLiteral("steps"), {1, 32}}, {QStringLiteral("barRadius"), {0, 100}}, {QStringLiteral("length"), {10, 4000}},
            {QStringLiteral("iconScale"), {0, 3}}}},
        {QStringLiteral("lyrics"), {
            {QStringLiteral("size"), {1, 400}}, {QStringLiteral("otherScale"), {0.1, 2}},
            {QStringLiteral("transitionTime"), {0, 10000}}, {QStringLiteral("linesBefore"), {0, 10}},
            {QStringLiteral("linesAfter"), {0, 10}}, {QStringLiteral("spacing"), {-50, 200}},
            {QStringLiteral("lineSpacing"), {0, 5}}, {QStringLiteral("distanceDim"), {0, 1}},
            {QStringLiteral("sweepSoftness"), {0, 4}}, {QStringLiteral("glow"), {0, 1}},
            {QStringLiteral("distanceBlur"), {0, 1}}, {QStringLiteral("scrollTime"), {0, 5000}},
            {QStringLiteral("gapMin"), {0.5, 60}}}},
        {QStringLiteral("fx"), {
            {QStringLiteral("glow"), {0, 1}}, {QStringLiteral("blur"), {0, 80}}, {QStringLiteral("spread"), {0, 1}},
            {QStringLiteral("shadowX"), {-400, 400}}, {QStringLiteral("shadowY"), {-400, 400}}}},
        {QStringLiteral("react"), {
            {QStringLiteral("scale"), {0, 2}}, {QStringLiteral("bounce"), {-400, 400}}, {QStringLiteral("rotate"), {-720, 720}},
            {QStringLiteral("opacity"), {0, 1}}, {QStringLiteral("glow"), {0, 1}}}},
        {QStringLiteral("anim"), {{QStringLiteral("speed"), {0.05, 10}}, {QStringLiteral("amount"), {0, 10}}}},
        // (a needle may turn around a point outside its own picture)
        {QStringLiteral("follow"), {
            {QStringLiteral("x"), {-4000, 4000}}, {QStringLiteral("y"), {-4000, 4000}}, {QStringLiteral("turn"), {-36000, 36000}},
            {QStringLiteral("size"), {0, 20}}, {QStringLiteral("opacity"), {-1, 1}}, {QStringLiteral("from"), {0, 1}},
            {QStringLiteral("to"), {0, 1}}, {QStringLiteral("originX"), {-20, 20}}, {QStringLiteral("originY"), {-20, 20}}}},
    };
    return ranges;
}

// Numbers the table doesn't know (a newer app's fields) still can't be absurd.
constexpr double kAnyNumberLimit = 10000;

// Clamps the numbers of one props/fx/react/anim/follow object. A known numeric field that holds anything
// but a number is dropped (the element uses its default): QML would happily do math with "1e7".
QJsonObject clampNumbers(QJsonObject obj, const QString &group)
{
    const Ranges ranges = numberRanges().value(group);
    for (auto it = obj.begin(); it != obj.end();) {
        const auto range = ranges.constFind(it.key());
        const QJsonValue v = it.value();
        const bool finite = v.isDouble() && std::isfinite(v.toDouble());
        if (range != ranges.constEnd()) {
            if (!finite) {
                it = obj.erase(it);
                continue;
            }
            *it = QJsonValue(std::clamp(v.toDouble(), range->first, range->second));
        } else if (v.isDouble()) {
            if (!finite) {
                it = obj.erase(it);
                continue;
            }
            *it = QJsonValue(std::clamp(v.toDouble(), -kAnyNumberLimit, kAnyNumberLimit));
        }
        ++it;
    }
    return obj;
}

double num(QStringView s)
{
    QString t = s.toString().trimmed();
    t.remove(QRegularExpression(QStringLiteral("[a-z%]+$")));
    return t.toDouble();
}

QString n2(double v) { return QString::number(std::round(v * 100) / 100, 'g', 10); }

// All or nothing: the old file stays as it was until the new one is complete (a full disk or a
// crash halfway never leaves a truncated player behind).
bool writeAtomically(const QString &path, const QByteArray &data)
{
    QSaveFile f(path);
    return f.open(QIODevice::WriteOnly) && f.write(data) == data.size() && f.commit();
}

bool writePlayer(const QString &path, const QJsonObject &obj, QString *error)
{
    // The limit on opening a player includes all its pictures and the JSON around them.
    const QByteArray data = QJsonDocument(obj).toJson(QJsonDocument::Indented);
    if (data.size() > kMaxSkinBytes) {
        *error = SkinManager::tr("Player too big (%1 MiB, max. 40 MiB)").arg(data.size() / (1024.0 * 1024), 0, 'f', 2);
        return false;
    }
    return writeAtomically(path, data);
}
} // namespace

SkinManager *SkinManager::s_instance = nullptr;

SkinManager *SkinManager::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new SkinManager(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

SkinManager::SkinManager(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    m_dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/necos-miniplayer/skins");
    m_cacheDir = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/necos-miniplayer/assets");
    QDir().mkpath(m_dir);
    QDir().mkpath(m_cacheDir);
    m_active = current(QSettings().value(QStringLiteral("skin/active"), kDefaultSkin).toString());
    // Only what you star (or make): nothing is starred for you.
    for (const auto &id : QSettings().value(QStringLiteral("skin/favorites")).toStringList()) {
        if (const QString now = current(id); !m_favorites.contains(now))
            m_favorites << now;
    }
    if (!exists(m_active))
        m_active = kDefaultSkin;

    // .neco files dropped straight into the folder show up in the gallery too.
    m_watcher.addPath(m_dir);
    m_watchDebounce.setSingleShot(true);
    m_watchDebounce.setInterval(300);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_watchDebounce, qOverload<>(&QTimer::start));
    connect(&m_watchDebounce, &QTimer::timeout, this, &SkinManager::notifyChanged);
    normalizeFolder();
    cleanAssetCache();
}

// Images and fonts unpacked from players (assetUrl) that no player has asked for in a month.
// They come back by themselves if a player needs them again.
void SkinManager::cleanAssetCache() const
{
    const QDateTime old = QDateTime::currentDateTime().addDays(-30);
    for (const auto &fi : QDir(m_cacheDir).entryInfoList(QDir::Files)) {
        if (fi.lastModified() < old)
            QFile::remove(fi.filePath());
    }
}

void SkinManager::normalizeFolder()
{
    // Files with "odd" names (spaces, accents) get a safe id so they can be loaded.
    static const QRegularExpression safe(QStringLiteral("^[a-z0-9][a-z0-9-]{0,60}$"));
    for (const auto &fi : QDir(m_dir).entryInfoList({QStringLiteral("*.neco")}, QDir::Files)) {
        if (!safe.match(fi.completeBaseName()).hasMatch())
            QFile::rename(fi.filePath(), m_dir + QLatin1Char('/') + uniqueId(fi.completeBaseName()) + kExtension);
    }
}

void SkinManager::notifyChanged()
{
    normalizeFolder();
    ++m_revision;
    emit skinsChanged();
}

void SkinManager::setActiveSkinId(const QString &id)
{
    if (id == m_active || !exists(id))
        return;
    m_active = id;
    QSettings().setValue(QStringLiteral("skin/active"), id);
    emit activeSkinIdChanged();
}

bool SkinManager::isBuiltin(const QString &id) const { return id.startsWith(kBuiltinPrefix); }

QString SkinManager::current(const QString &id)
{
    if (!id.startsWith(kBuiltinPrefix) || QFile::exists(QStringLiteral(":/skins/%1.neco").arg(id.mid(kBuiltinPrefix.size()))))
        return id;
    const QString now = kSuccessors.value(id.mid(kBuiltinPrefix.size()));
    return now.isEmpty() ? id : kBuiltinPrefix + now;
}

bool SkinManager::exists(const QString &id) const
{
    const QString p = pathFor(id);
    if (p.isEmpty())
        return false;
    QFile f(p);
    if (!f.open(QIODevice::ReadOnly) || f.size() > kMaxSkinBytes)
        return false;
    auto obj = QJsonDocument::fromJson(f.readAll()).object();
    return validate(obj).isEmpty();
}

QStringList SkinManager::suggestedPlayers()
{
    return {QStringLiteral("builtin:card"), QStringLiteral("builtin:bar"), QStringLiteral("builtin:cassette"),
            QStringLiteral("builtin:vu"), QStringLiteral("builtin:window-cat"), QStringLiteral("builtin:dusk")};
}

bool SkinManager::hasFile(const QString &id) const
{
    const QString p = pathFor(id);
    return !p.isEmpty() && QFile::exists(p);
}

QString SkinManager::pathFor(const QString &id) const
{
    static const QRegularExpression safe(QStringLiteral("^[a-z0-9][a-z0-9-]{0,60}$"));
    if (isBuiltin(id)) {
        const QString name = id.mid(kBuiltinPrefix.size());
        return safe.match(name).hasMatch() ? QStringLiteral(":/skins/%1.neco").arg(name) : QString();
    }
    if (!safe.match(id).hasMatch())
        return {};
    return m_dir + QLatin1Char('/') + id + kExtension;
}

QString SkinManager::uniqueId(const QString &name) const
{
    const QString base = slug(name);
    QString id = base;
    for (int i = 2; QFile::exists(pathFor(id)); ++i)
        id = base + QLatin1Char('-') + QString::number(i);
    return id;
}

QVariantList SkinManager::listSkins() const
{
    QVariantList builtins, user;
    QSet<QString> seen;
    auto read = [&](const QString &id, const QFileInfo &fi, bool builtin) {
        const QString path = fi.filePath();
        seen.insert(path);
        Listed &cached = m_listed[path];
        if (cached.size != fi.size() || cached.modified != fi.lastModified()) {
            cached = Listed{fi.lastModified(), fi.size(), {}, 0, 0};
            QFile f(path);
            if (!f.open(QIODevice::ReadOnly) || f.size() > kMaxSkinBytes)
                return;
            auto obj = QJsonDocument::fromJson(f.readAll()).object();
            if (!validate(obj).isEmpty())
                return;
            cached.meta = obj.value(QStringLiteral("meta")).toObject();
            cached.width = obj.value(QStringLiteral("canvas")).toObject().value(QStringLiteral("width")).toDouble();
            cached.height = obj.value(QStringLiteral("canvas")).toObject().value(QStringLiteral("height")).toDouble();
        }
        if (cached.meta.isEmpty())
            return;
        const QJsonObject &meta = cached.meta;
        const QString name = meta.value(QStringLiteral("name")).toString(id);
        const QString description = meta.value(QStringLiteral("description")).toString();
        (builtin ? builtins : user) << QVariantMap{
            {QStringLiteral("id"), id},
            {QStringLiteral("name"), name},
            // Built-in templates are translated; your own players keep the name you gave them.
            {QStringLiteral("displayName"), builtin ? QCoreApplication::translate("Templates", name.toUtf8().constData()) : name},
            {QStringLiteral("displayDescription"), builtin ? QCoreApplication::translate("Templates", description.toUtf8().constData()) : description},
            {QStringLiteral("author"), meta.value(QStringLiteral("author")).toString()},
            {QStringLiteral("description"), description},
            {QStringLiteral("tags"), meta.value(QStringLiteral("tags")).toVariant().toStringList()},
            {QStringLiteral("width"), cached.width},
            {QStringLiteral("height"), cached.height},
            {QStringLiteral("builtin"), builtin},
            {QStringLiteral("favorite"), m_favorites.contains(id)},
            {QStringLiteral("active"), id == m_active},
        };
    };
    for (const auto &fi : QDir(QStringLiteral(":/skins")).entryInfoList({QStringLiteral("*.neco")}, QDir::Files))
        read(kBuiltinPrefix + fi.completeBaseName(), fi, true);
    for (const auto &fi : QDir(m_dir).entryInfoList({QStringLiteral("*.neco")}, QDir::Files, QDir::Time))
        read(fi.completeBaseName(), fi, false);
    for (auto it = m_listed.begin(); it != m_listed.end();) // deleted files
        it = seen.contains(it.key()) ? std::next(it) : m_listed.erase(it);

    auto rank = [](const QVariant &v) {
        const int i = kBuiltinOrder.indexOf(v.toMap().value(QStringLiteral("id")).toString().mid(kBuiltinPrefix.size()));
        return i < 0 ? 999 : i;
    };
    std::stable_sort(builtins.begin(), builtins.end(), [&](const QVariant &a, const QVariant &b) { return rank(a) < rank(b); });
    return user + builtins; // yours first, the templates after
}

QString SkinManager::loadSkin(const QString &id) const
{
    QFile f(pathFor(id));
    if (pathFor(id).isEmpty() || !f.open(QIODevice::ReadOnly) || f.size() > kMaxSkinBytes)
        return {};
    auto obj = QJsonDocument::fromJson(f.readAll()).object();
    if (!validate(obj).isEmpty())
        return {};
    obj.insert(QStringLiteral("id"), id);
    if (isBuiltin(id)) {
        // Built-in templates speak the app's language: their name, description and layer names
        // (a copy made with "Customize" keeps them that way).
        auto meta = obj.value(QStringLiteral("meta")).toObject();
        for (const auto &k : {QStringLiteral("name"), QStringLiteral("description")})
            meta[k] = QCoreApplication::translate("Templates", meta.value(k).toString().toUtf8().constData());
        obj[QStringLiteral("meta")] = meta;
        QJsonArray elements;
        for (const auto &v : obj.value(QStringLiteral("elements")).toArray()) {
            QJsonObject el = v.toObject();
            el[QStringLiteral("name")] = QCoreApplication::translate("Layers", el.value(QStringLiteral("name")).toString().toUtf8().constData());
            elements.append(el);
        }
        obj[QStringLiteral("elements")] = elements;
    }
    return QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact));
}

QString SkinManager::saveSkin(const QString &json)
{
    bool isNew = false;
    const QString id = writeSkin(QJsonDocument::fromJson(json.toUtf8()).object(), &isNew);
    if (id.isEmpty())
        return {};
    if (isNew && !m_favorites.contains(id)) { // players you make or import are starred right away
        m_favorites << id;
        QSettings().setValue(QStringLiteral("skin/favorites"), m_favorites);
        emit favoritesChanged();
    }
    notifyChanged();
    emit skinSaved(id);
    return id;
}

// Writes the player to its file, nothing else: no favorites, no signals (saveSkin and the pack
// import do those, the import once for the whole pack).
QString SkinManager::writeSkin(QJsonObject obj, bool *isNew)
{
    m_saveError.clear();
    if (!validate(obj).isEmpty())
        return {};
    QString id = obj.value(QStringLiteral("id")).toString();
    if (id.isEmpty() || isBuiltin(id) || pathFor(id).isEmpty())
        id = uniqueId(obj.value(QStringLiteral("meta")).toObject().value(QStringLiteral("name")).toString());
    obj.remove(QStringLiteral("id"));

    *isNew = !QFile::exists(pathFor(id));
    return writePlayer(pathFor(id), obj, &m_saveError) ? id : QString();
}

QString SkinManager::duplicateSkin(const QString &id)
{
    const QString txt = loadSkin(id);
    if (txt.isEmpty())
        return {};
    auto obj = QJsonDocument::fromJson(txt.toUtf8()).object();
    obj.remove(QStringLiteral("id"));
    auto meta = obj.value(QStringLiteral("meta")).toObject();
    meta[QStringLiteral("name")] = meta.value(QStringLiteral("name")).toString() + tr(" (copy)");
    if (isBuiltin(id))
        meta[QStringLiteral("author")] = QString();
    obj[QStringLiteral("meta")] = meta;
    return saveSkin(QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact)));
}

bool SkinManager::deleteSkin(const QString &id)
{
    if (isBuiltin(id) || pathFor(id).isEmpty() || !QFile::remove(pathFor(id)))
        return false;
    forget(id);
    return true;
}

QVariantMap SkinManager::removeSkin(const QString &id)
{
    const QString path = pathFor(id);
    if (isBuiltin(id) || path.isEmpty() || !QFile::exists(path))
        return {{QStringLiteral("ok"), false}};
    // The gallery only asked to move it to the trash. Tests never touch the real trash.
    if (QStandardPaths::isTestModeEnabled() || !QFile::moveToTrash(path))
        return {{QStringLiteral("ok"), false}};
    forget(id);
    return {{QStringLiteral("ok"), true}, {QStringLiteral("trashed"), true}};
}

void SkinManager::forget(const QString &id)
{
    if (id == m_active)
        setActiveSkinId(kDefaultSkin);
    if (m_favorites.removeAll(id)) {
        QSettings().setValue(QStringLiteral("skin/favorites"), m_favorites);
        emit favoritesChanged();
    }
    notifyChanged();
}

QString SkinManager::suggestedFileName(const QString &json) const
{
    const auto obj = QJsonDocument::fromJson(json.toUtf8()).object();
    return slug(obj.value(QStringLiteral("meta")).toObject().value(QStringLiteral("name")).toString()) + kExtension;
}

QString SkinManager::exportSkin(const QString &json, const QUrl &file) const
{
    auto obj = QJsonDocument::fromJson(json.toUtf8()).object();
    const QString err = validate(obj);
    if (!err.isEmpty())
        return err;
    obj.remove(QStringLiteral("id"));
    QString path = file.isLocalFile() ? file.toLocalFile() : file.toString();
    if (!path.endsWith(kExtension))
        path += kExtension;
    QString error;
    if (!writePlayer(path, obj, &error))
        return error.isEmpty() ? tr("Could not write to %1").arg(path) : error;
    return {};
}

QVariantMap SkinManager::importSkin(const QUrl &file)
{
    auto fail = [](const QString &e) { return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), e}}; };
    QFile f(file.isLocalFile() ? file.toLocalFile() : file.toString());
    if (!f.open(QIODevice::ReadOnly))
        return fail(tr("Could not open the file"));
    // A template pack: a ZIP of players (whatever the file is called, its first bytes say so).
    if (f.fileName().endsWith(kPackExtension, Qt::CaseInsensitive) || f.peek(4) == QByteArray("PK\x03\x04", 4))
        return importPack(f);
    if (f.size() > kMaxSkinBytes)
        return fail(tr("File too large (max. 40 MB)"));
    QJsonParseError pe;
    auto obj = QJsonDocument::fromJson(f.readAll(), &pe).object();
    if (pe.error != QJsonParseError::NoError)
        return fail(tr("This file is not a valid .neco player"));
    const QString err = validate(obj);
    if (!err.isEmpty())
        return fail(err);
    obj.remove(QStringLiteral("id")); // never trust the sender's id: avoids overwriting local players
    const QString id = saveSkin(QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact)));
    if (id.isEmpty())
        return fail(m_saveError.isEmpty() ? tr("Could not save the imported player") : m_saveError);
    return {{QStringLiteral("ok"), true}, {QStringLiteral("id"), id},
            {QStringLiteral("name"), obj.value(QStringLiteral("meta")).toObject().value(QStringLiteral("name")).toString()}};
}

QVariantMap SkinManager::importPack(QFile &f)
{
    auto fail = [](const QString &e) { return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), e}}; };
    if (f.size() > kMaxPackBytes)
        return fail(tr("File too large (max. %1 MB)").arg(kMaxPackBytes / 1024 / 1024));
    QString error;
    const auto entries = NecoPack::read(f.readAll(), &error);
    if (!error.isEmpty())
        return fail(error);
    // Every player is checked first: a pack goes in whole or not at all.
    QList<QJsonObject> players;
    for (const auto &e : entries) {
        if (!e.name.endsWith(kExtension, Qt::CaseInsensitive))
            continue; // LICENSE, README, pictures for the shop page…
        // What the macOS Finder adds when it zips a folder ("__MACOSX/…", "._one.neco"): not players.
        if (e.name.startsWith(QStringLiteral("__MACOSX/")) || e.name.contains(QStringLiteral("/__MACOSX/"))
            || QFileInfo(e.name).fileName().startsWith(QStringLiteral("._")))
            continue;
        if (players.size() >= kMaxPackPlayers)
            return fail(tr("This pack has too many players (max. %1)").arg(kMaxPackPlayers));
        QJsonParseError pe;
        auto obj = QJsonDocument::fromJson(e.data, &pe).object();
        const QString why = pe.error != QJsonParseError::NoError ? tr("This file is not a valid .neco player") : validate(obj);
        if (!why.isEmpty())
            return fail(QStringLiteral("%1: %2").arg(QFileInfo(e.name).fileName(), why));
        obj.remove(QStringLiteral("id"));
        players << obj;
    }
    if (players.isEmpty())
        return fail(tr("There are no players in this pack"));
    // All written first, then one change for the whole pack (not a gallery rebuild per player).
    QString firstId, firstName;
    QStringList saved;
    bool starred = false;
    for (const auto &obj : std::as_const(players)) {
        bool isNew = false;
        const QString id = writeSkin(obj, &isNew);
        if (id.isEmpty())
            continue;
        if (firstId.isEmpty()) {
            firstId = id;
            firstName = obj.value(QStringLiteral("meta")).toObject().value(QStringLiteral("name")).toString();
        }
        if (isNew && !m_favorites.contains(id)) {
            m_favorites << id;
            starred = true;
        }
        saved << id;
    }
    if (starred) {
        QSettings().setValue(QStringLiteral("skin/favorites"), m_favorites);
        emit favoritesChanged();
    }
    if (saved.isEmpty())
        return fail(tr("Could not save the imported player"));
    notifyChanged();
    for (const auto &id : std::as_const(saved))
        emit skinSaved(id);
    return {{QStringLiteral("ok"), true}, {QStringLiteral("id"), firstId}, {QStringLiteral("name"), firstName},
            {QStringLiteral("count"), saved.size()}, {QStringLiteral("pack"), QFileInfo(f.fileName()).completeBaseName()}};
}

int SkinManager::formatVersion()
{
    return kFormatVersion;
}

QString SkinManager::validate(QJsonObject &skin)
{
    const QString fmt = skin.value(QStringLiteral("format")).toString();
    if (fmt != kFormat && fmt != QLatin1String("miniplayer-skin"))
        return tr("This is not a Neco's Miniplayer player file");
    const int version = skin.value(QStringLiteral("version")).toInt(1);
    if (version > kFormatVersion)
        return tr("This player was made with a newer version of the app");
    skin[QStringLiteral("format")] = kFormat;
    skin[QStringLiteral("version")] = kFormatVersion;

    auto meta = skin.value(QStringLiteral("meta")).toObject();
    QString name = meta.value(QStringLiteral("name")).toString().simplified().left(80);
    meta[QStringLiteral("name")] = name.isEmpty() ? tr("Untitled player") : name;
    meta[QStringLiteral("author")] = meta.value(QStringLiteral("author")).toString().simplified().left(80);
    meta[QStringLiteral("description")] = meta.value(QStringLiteral("description")).toString().left(500);
    if (meta.contains(QStringLiteral("sample"))) // the sample song it is shown with (Samples.js has 8)
        meta[QStringLiteral("sample")] = qBound(0, meta.value(QStringLiteral("sample")).toInt(), 7);
    skin[QStringLiteral("meta")] = meta;

    auto canvas = skin.value(QStringLiteral("canvas")).toObject();
    canvas[QStringLiteral("width")] = qBound(40, canvas.value(QStringLiteral("width")).toInt(360), 2000);
    canvas[QStringLiteral("height")] = qBound(40, canvas.value(QStringLiteral("height")).toInt(140), 2000);
    skin[QStringLiteral("canvas")] = canvas;

    // How the player behaves on screen (window buttons, resizing, effects): known values only.
    if (skin.contains(QStringLiteral("window"))) {
        const QJsonObject w = skin.value(QStringLiteral("window")).toObject();
        QJsonObject fixed;
        auto pick = [&w, &fixed](const QString &k, const QStringList &allowed) {
            if (allowed.contains(w.value(k).toString()))
                fixed[k] = w.value(k).toString();
        };
        pick(QStringLiteral("chrome"), {QStringLiteral("doubleclick"), QStringLiteral("hover"), QStringLiteral("never")});
        pick(QStringLiteral("resize"), {QStringLiteral("fixed"), QStringLiteral("scale"), QStringLiteral("free")});
        static const QStringList songEffects = {
            QStringLiteral("ripple"), QStringLiteral("pulse"), QStringLiteral("pop"), QStringLiteral("bounce"), QStringLiteral("jelly"),
            QStringLiteral("shake"), QStringLiteral("spin"), QStringLiteral("shine"), QStringLiteral("flash"), QStringLiteral("colorwave"),
            QStringLiteral("wave"), QStringLiteral("zoomblur"), QStringLiteral("split"), QStringLiteral("glitch"), QStringLiteral("flicker"), QStringLiteral("pixelate"),
            QStringLiteral("sparkles"), QStringLiteral("hearts"), QStringLiteral("stars"), QStringLiteral("notes"), QStringLiteral("none")};
        static const QStringList clickEffects = {
            QStringLiteral("ripple"), QStringLiteral("ring"), QStringLiteral("glow"), QStringLiteral("shine"), QStringLiteral("sparkles"),
            QStringLiteral("hearts"), QStringLiteral("stars"), QStringLiteral("notes"), QStringLiteral("none")};
        pick(QStringLiteral("songChange"), songEffects);
        pick(QStringLiteral("clickEffect"), clickEffects);
        // Colors: "#AARRGGBB", "#RRGGBB" or an album-art color ("auto:main"…).
        static const QRegularExpression colorRx(QStringLiteral("^(#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})|auto:(main|second|dark|light|text)(/\\d{1,3})?)$"));
        for (const auto &k : {QStringLiteral("songChangeColor"), QStringLiteral("clickColor")}) {
            if (colorRx.match(w.value(k).toString()).hasMatch())
                fixed[k] = w.value(k).toString();
        }
        auto range = [&w, &fixed](const QString &k, double lo, double hi) {
            const QJsonValue v = w.value(k);
            if (v.isDouble() && std::isfinite(v.toDouble()))
                fixed[k] = std::clamp(v.toDouble(), lo, hi);
        };
        range(QStringLiteral("songChangeStrength"), 0.2, 2.0);
        range(QStringLiteral("songChangeTime"), 0.0, 4000.0);
        range(QStringLiteral("clickSize"), 0.4, 2.5);
        range(QStringLiteral("albumTintAmount"), 0.0, 1.0);
        for (const auto &k : {QStringLiteral("clickRipple"), QStringLiteral("albumTint")}) {
            if (w.value(k).isBool())
                fixed[k] = w.value(k).toBool();
        }
        for (const auto &k : {QStringLiteral("minWidth"), QStringLiteral("maxWidth"), QStringLiteral("minHeight"), QStringLiteral("maxHeight")}) {
            const QJsonValue v = w.value(k);
            if (v.isDouble() && std::isfinite(v.toDouble()))
                fixed[k] = std::clamp(v.toDouble(), 40.0, 4000.0);
        }
        // A minimum above the maximum can't be honored: fall back to the defaults for that axis.
        for (const auto &[lo, hi] : {std::pair{QStringLiteral("minWidth"), QStringLiteral("maxWidth")},
                                     std::pair{QStringLiteral("minHeight"), QStringLiteral("maxHeight")}}) {
            if (fixed.contains(lo) && fixed.contains(hi) && fixed.value(lo).toDouble() > fixed.value(hi).toDouble()) {
                fixed.remove(lo);
                fixed.remove(hi);
            }
        }
        if (fixed.isEmpty())
            skin.remove(QStringLiteral("window"));
        else
            skin[QStringLiteral("window")] = fixed;
    }

    // Only known types get through and every number is checked: a skin is data, never code.
    QJsonArray clean;
    for (const auto &v : skin.value(QStringLiteral("elements")).toArray()) {
        QJsonObject el = v.toObject();
        if (!kElementTypes.contains(el.value(QStringLiteral("type")).toString()))
            continue;
        auto number = [&el](const QString &k, double def, double lo, double hi) {
            double d = el.value(k).isDouble() ? el.value(k).toDouble() : def;
            if (!std::isfinite(d))
                d = def;
            el[k] = std::clamp(d, lo, hi);
        };
        number(QStringLiteral("x"), 0, -4000, 4000);
        number(QStringLiteral("y"), 0, -4000, 4000);
        number(QStringLiteral("w"), 50, 1, 4000);
        number(QStringLiteral("h"), 50, 1, 4000);
        number(QStringLiteral("rotation"), 0, -3600, 3600);
        number(QStringLiteral("opacity"), 1, 0, 1);
        el[QStringLiteral("visible")] = el.value(QStringLiteral("visible")).toBool(true);
        for (const auto &k : {QStringLiteral("props"), QStringLiteral("fx"), QStringLiteral("react"), QStringLiteral("anim")}) {
            if (!el.value(k).isObject())
                el[k] = QJsonObject();
        }
        if (version < 2)
            migrateFromV1(el);
        if (version < 3)
            migrateCustomShapes(el);
        migrateLyrics(el);
        // The numbers inside: props by element type, the others by their own table.
        el[QStringLiteral("props")] = clampNumbers(el.value(QStringLiteral("props")).toObject(), el.value(QStringLiteral("type")).toString());
        for (const auto &k : {QStringLiteral("fx"), QStringLiteral("react"), QStringLiteral("anim")})
            el[k] = clampNumbers(el.value(k).toObject(), k);
        // (only in the players that use it: the others stay as they were written)
        if (el.value(QStringLiteral("follow")).isObject())
            el[QStringLiteral("follow")] = clampNumbers(el.value(QStringLiteral("follow")).toObject(), QStringLiteral("follow"));
        else
            el.remove(QStringLiteral("follow"));
        // Per-corner radii: exactly four finite numbers, or nothing.
        QJsonObject props = el.value(QStringLiteral("props")).toObject();
        if (props.contains(QStringLiteral("corners"))) {
            const QJsonArray c = props.value(QStringLiteral("corners")).toArray();
            bool ok = c.size() == 4;
            QJsonArray fixed;
            for (const auto &r : c) {
                ok = ok && r.isDouble() && std::isfinite(r.toDouble());
                fixed.append(std::clamp(r.toDouble(), 0.0, 4000.0));
            }
            if (ok)
                props[QStringLiteral("corners")] = fixed;
            else
                props.remove(QStringLiteral("corners"));
            el[QStringLiteral("props")] = props;
        }
        // Resizing constraints (Figma-like pins) and "hide when smaller than": known values only.
        if (el.contains(QStringLiteral("pin"))) {
            static const QStringList hModes = {QStringLiteral("left"), QStringLiteral("right"), QStringLiteral("center"),
                                               QStringLiteral("stretch"), QStringLiteral("scale")};
            static const QStringList vModes = {QStringLiteral("top"), QStringLiteral("bottom"), QStringLiteral("center"),
                                               QStringLiteral("stretch"), QStringLiteral("scale")};
            const QJsonObject pin = el.value(QStringLiteral("pin")).toObject();
            QJsonObject fixed;
            if (hModes.contains(pin.value(QStringLiteral("h")).toString()))
                fixed[QStringLiteral("h")] = pin.value(QStringLiteral("h")).toString();
            if (vModes.contains(pin.value(QStringLiteral("v")).toString()))
                fixed[QStringLiteral("v")] = pin.value(QStringLiteral("v")).toString();
            if (fixed.isEmpty())
                el.remove(QStringLiteral("pin"));
            else
                el[QStringLiteral("pin")] = fixed;
        }
        for (const auto &k : {QStringLiteral("hideBelowW"), QStringLiteral("hideBelowH")}) {
            if (!el.contains(k))
                continue;
            const QJsonValue v = el.value(k);
            if (v.isDouble() && std::isfinite(v.toDouble()) && v.toDouble() > 0)
                el[k] = std::min(v.toDouble(), 4000.0);
            else
                el.remove(k);
        }
        for (const auto &k : {QStringLiteral("name"), QStringLiteral("show"), QStringLiteral("click")}) {
            if (el.contains(k) && !el.value(k).isString())
                el.remove(k);
        }
        clean.append(el);
    }
    if (clean.size() > 300)
        return tr("Too many elements (max. 300)");
    skin[QStringLiteral("elements")] = clean;

    QJsonObject assets;
    const auto rawAssets = skin.value(QStringLiteral("assets")).toObject();
    for (auto it = rawAssets.begin(); it != rawAssets.end(); ++it) {
        const QString data = it.value().toString();
        const QString mime = data.mid(5, data.indexOf(QLatin1Char(';')) - 5);
        if (data.startsWith(QStringLiteral("data:")) && data.contains(QStringLiteral(";base64,")) && isAllowedAssetMime(mime)
            && data.size() < kMaxAssetBytes * 4 / 3 + 200 && !it.key().contains(QLatin1Char('/')))
            assets.insert(it.key().left(120), data);
    }
    skin[QStringLiteral("assets")] = assets;
    return {};
}

QString SkinManager::validateJson(const QByteArray &json, QString *error)
{
    QString why;
    QJsonObject obj;
    if (json.size() > kMaxSkinBytes) {
        why = tr("File too large (max. 40 MB)");
    } else {
        QJsonParseError pe;
        obj = QJsonDocument::fromJson(json, &pe).object();
        why = pe.error != QJsonParseError::NoError ? tr("This file is not a valid .neco player") : validate(obj);
    }
    if (error)
        *error = why;
    return why.isEmpty() ? QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact)) : QString();
}

QVariantMap SkinManager::numberLimits() const
{
    QVariantMap out;
    const auto &all = numberRanges();
    for (auto group = all.begin(); group != all.end(); ++group) {
        QVariantMap fields;
        for (auto it = group->begin(); it != group->end(); ++it)
            fields.insert(it.key(), QVariantList{it->first, it->second});
        out.insert(group.key(), fields);
    }
    return out;
}

QVariantMap SkinManager::fileToAsset(const QUrl &file) const
{
    auto fail = [](const QString &e) { return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), e}}; };
    QFile f(file.isLocalFile() ? file.toLocalFile() : file.toString());
    if (!f.open(QIODevice::ReadOnly))
        return fail(tr("Could not open the file"));
    if (f.size() > kMaxAssetBytes)
        return fail(tr("File too large (max. 12 MB)"));
    const QByteArray bytes = f.readAll();
    const QString mime = QMimeDatabase().mimeTypeForFileNameAndData(f.fileName(), bytes).name();
    if (!isAllowedAssetMime(mime))
        return fail(tr("This doesn't look like an image, GIF or font"));
    const bool font = !mime.startsWith(QStringLiteral("image/"));
    QVariantMap out{
        {QStringLiteral("ok"), true},
        {QStringLiteral("kind"), font ? QStringLiteral("font") : QStringLiteral("image")},
        {QStringLiteral("name"), QFileInfo(f.fileName()).fileName()},
        {QStringLiteral("data"), QStringLiteral("data:%1;base64,%2").arg(mime, QString::fromLatin1(bytes.toBase64()))},
    };
    if (!font) {
        QBuffer buf;
        buf.setData(bytes);
        QImageReader reader(&buf);
        const QSize size = reader.size();
        out.insert(QStringLiteral("width"), size.width());
        out.insert(QStringLiteral("height"), size.height());
    }
    return out;
}

QVariantMap SkinManager::importSvgShape(const QUrl &file) const
{
    QFile f(file.isLocalFile() ? file.toLocalFile() : file.toString());
    if (!f.open(QIODevice::ReadOnly) || f.size() > 4 * 1024 * 1024)
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), tr("Could not open the SVG")}};
    return svgToPath(f.readAll());
}

QVariantMap SkinManager::svgToPath(const QByteArray &svg)
{
    QXmlStreamReader xml(svg);
    QStringList parts;
    QString viewBox, warning;
    bool evenOdd = false; // fill-rule="evenodd" somewhere: overlaps cut holes, as in the file
    QList<QPointF> offsets{QPointF()};
    int hiddenDepth = 0; // inside <defs>, <clipPath>… nothing is visible
    static const QStringList hiddenTags = {QStringLiteral("defs"), QStringLiteral("clipPath"), QStringLiteral("mask"),
                                           QStringLiteral("symbol"), QStringLiteral("pattern"), QStringLiteral("marker")};
    static const QRegularExpression translateRe(QStringLiteral("^\\s*translate\\(\\s*([-0-9.eE]+)[\\s,]*([-0-9.eE]+)?\\s*\\)\\s*$"));

    while (!xml.atEnd()) {
        const auto token = xml.readNext();
        if (token == QXmlStreamReader::EndElement) {
            if (hiddenTags.contains(xml.name().toString()))
                --hiddenDepth;
            offsets.removeLast();
            continue;
        }
        if (token != QXmlStreamReader::StartElement)
            continue;
        const QString tag = xml.name().toString();
        const auto a = xml.attributes();
        QPointF off = offsets.last();
        bool transformOk = true;
        if (a.hasAttribute(QStringLiteral("transform"))) {
            const auto m = translateRe.match(a.value(QStringLiteral("transform")).toString());
            if (m.hasMatch())
                off += QPointF(m.captured(1).toDouble(), m.captured(2).toDouble());
            else
                transformOk = false;
        }
        offsets.append(off);
        if (hiddenTags.contains(tag))
            ++hiddenDepth;
        if (hiddenDepth > 0)
            continue;

        if (tag == QLatin1String("svg")) {
            if (viewBox.isEmpty()) {
                viewBox = a.value(QStringLiteral("viewBox")).toString().simplified().replace(QLatin1Char(','), QLatin1Char(' '));
                if (viewBox.isEmpty() && a.hasAttribute(QStringLiteral("width")))
                    viewBox = QStringLiteral("0 0 %1 %2").arg(n2(num(a.value(QStringLiteral("width")))), n2(num(a.value(QStringLiteral("height")))));
            }
            continue;
        }

        QString d;
        const double ox = off.x(), oy = off.y();
        const QString style = a.value(QStringLiteral("style")).toString();
        if (a.value(QStringLiteral("fill-rule")) == QLatin1String("evenodd") || style.contains(QLatin1String("fill-rule:evenodd"))
            || style.contains(QLatin1String("fill-rule: evenodd")))
            evenOdd = true;
        if (tag == QLatin1String("path")) {
            d = a.value(QStringLiteral("d")).toString().simplified();
            if (!off.isNull())
                transformOk = false; // an offset path would need every coordinate rewritten
        } else if (tag == QLatin1String("rect")) {
            const double x = num(a.value(QStringLiteral("x"))) + ox, y = num(a.value(QStringLiteral("y"))) + oy;
            const double w = num(a.value(QStringLiteral("width"))), h = num(a.value(QStringLiteral("height")));
            double rx = num(a.value(QStringLiteral("rx"))), ry = a.hasAttribute(QStringLiteral("ry")) ? num(a.value(QStringLiteral("ry"))) : rx;
            if (!a.hasAttribute(QStringLiteral("rx")))
                rx = ry;
            rx = std::min(rx, w / 2);
            ry = std::min(ry, h / 2);
            if (rx <= 0 || ry <= 0) {
                d = QStringLiteral("M%1 %2 H%3 V%4 H%1 Z").arg(n2(x), n2(y), n2(x + w), n2(y + h));
            } else {
                const QString arc = QStringLiteral(" A%1 %2 0 0 1 ").arg(n2(rx), n2(ry));
                d = QStringLiteral("M%1 %2 H%3").arg(n2(x + rx), n2(y), n2(x + w - rx)) + arc + QStringLiteral("%1 %2").arg(n2(x + w), n2(y + ry))
                    + QStringLiteral(" V%1").arg(n2(y + h - ry)) + arc + QStringLiteral("%1 %2").arg(n2(x + w - rx), n2(y + h))
                    + QStringLiteral(" H%1").arg(n2(x + rx)) + arc + QStringLiteral("%1 %2").arg(n2(x), n2(y + h - ry))
                    + QStringLiteral(" V%1").arg(n2(y + ry)) + arc + QStringLiteral("%1 %2 Z").arg(n2(x + rx), n2(y));
            }
        } else if (tag == QLatin1String("circle") || tag == QLatin1String("ellipse")) {
            const double cx = num(a.value(QStringLiteral("cx"))) + ox, cy = num(a.value(QStringLiteral("cy"))) + oy;
            const double rx = tag == QLatin1String("circle") ? num(a.value(QStringLiteral("r"))) : num(a.value(QStringLiteral("rx")));
            const double ry = tag == QLatin1String("circle") ? rx : num(a.value(QStringLiteral("ry")));
            d = QStringLiteral("M%1 %2 A%3 %4 0 1 1 %5 %2 A%3 %4 0 1 1 %1 %2 Z")
                    .arg(n2(cx - rx), n2(cy), n2(rx), n2(ry), n2(cx + rx));
        } else if (tag == QLatin1String("polygon") || tag == QLatin1String("polyline") || tag == QLatin1String("line")) {
            QList<double> pts;
            if (tag == QLatin1String("line")) {
                pts = {num(a.value(QStringLiteral("x1"))), num(a.value(QStringLiteral("y1"))), num(a.value(QStringLiteral("x2"))), num(a.value(QStringLiteral("y2")))};
            } else {
                const auto tokens = a.value(QStringLiteral("points")).toString().split(QRegularExpression(QStringLiteral("[\\s,]+")), Qt::SkipEmptyParts);
                for (const auto &t : tokens)
                    pts << t.toDouble();
            }
            for (int i = 0; i + 1 < pts.size(); i += 2)
                d += (i == 0 ? QStringLiteral("M") : QStringLiteral(" L")) + n2(pts[i] + ox) + QLatin1Char(' ') + n2(pts[i + 1] + oy);
            if (tag == QLatin1String("polygon") && !d.isEmpty())
                d += QStringLiteral(" Z");
        } else {
            continue;
        }
        if (!transformOk)
            warning = tr("Some SVG transforms were ignored — the shape may look slightly different.");
        if (!d.isEmpty())
            parts << d;
    }
    if (xml.hasError())
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), tr("Invalid SVG: %1").arg(xml.errorString())}};
    if (parts.isEmpty())
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), tr("No shape found in this SVG")}};
    return {{QStringLiteral("ok"), true}, {QStringLiteral("path"), parts.join(QLatin1Char(' '))},
            {QStringLiteral("viewBox"), viewBox}, {QStringLiteral("warning"), warning},
            {QStringLiteral("fillRule"), evenOdd ? QStringLiteral("evenodd") : QStringLiteral("nonzero")}};
}

QUrl SkinManager::assetUrl(const QString &dataUri)
{
    const int comma = dataUri.indexOf(QLatin1Char(','));
    const int semi = dataUri.indexOf(QLatin1Char(';'));
    if (!dataUri.startsWith(QStringLiteral("data:")) || comma < 0 || semi < 0 || semi > comma)
        return {};
    const QString mime = dataUri.mid(5, semi - 5);
    if (!isAllowedAssetMime(mime))
        return {};
    const QString key = QString::fromLatin1(QCryptographicHash::hash(dataUri.toUtf8(), QCryptographicHash::Sha1).toHex());
    if (auto it = m_assetCache.constFind(key); it != m_assetCache.constEnd() && QFile::exists(it->toLocalFile()))
        return it.value();

    const QString path = m_cacheDir + QLatin1Char('/') + key + QLatin1Char('.') + extensionForMime(mime);
    if (QFile f(path); f.exists()) {
        // Still in use: the cache cleanup (a month without use) leaves it alone.
        if (f.open(QIODevice::Append))
            f.setFileTime(QDateTime::currentDateTime(), QFileDevice::FileModificationTime);
    } else {
        QDir().mkpath(m_cacheDir);
        // (a half-written image would stay in the cache, broken, under its final name)
        if (!writeAtomically(path, QByteArray::fromBase64(dataUri.mid(comma + 1).toLatin1())))
            return {};
    }
    const QUrl url = QUrl::fromLocalFile(path);
    m_assetCache.insert(key, url);
    return url;
}

void SkinManager::openSkinsFolder() const { QDesktopServices::openUrl(QUrl::fromLocalFile(m_dir)); }

void SkinManager::setFavorite(const QString &id, bool on)
{
    if (on == m_favorites.contains(id) || (on && !exists(id)))
        return;
    if (on)
        m_favorites << id;
    else
        m_favorites.removeAll(id);
    QSettings().setValue(QStringLiteral("skin/favorites"), m_favorites);
    emit favoritesChanged();
    emit skinsChanged();
}
