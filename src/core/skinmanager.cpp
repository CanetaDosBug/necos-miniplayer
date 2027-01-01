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
#include <QQuickItemGrabResult>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QThreadPool>
#include <QXmlStreamReader>
#include <algorithm>
#include <cmath>
#ifdef Q_OS_WIN
#include <windows.h>
#endif

namespace {
const QString kBuiltinPrefix = QStringLiteral("builtin:");
constexpr qint64 kMaxSkinBytes = 40 * 1024 * 1024;
constexpr qint64 kMaxAssetBytes = 12 * 1024 * 1024;
constexpr int kMaxAssetName = 120;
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
    QStringLiteral("card"), QStringLiteral("bar"), QStringLiteral("cover"), QStringLiteral("controls"),
    QStringLiteral("spine"), QStringLiteral("clock"), QStringLiteral("poster"), QStringLiteral("cassette"),
    QStringLiteral("tuner"), QStringLiteral("vu"), QStringLiteral("deck"), QStringLiteral("turntable"),
    QStringLiteral("sleeve"), QStringLiteral("chat-noir"), QStringLiteral("window-cat"), QStringLiteral("museum"),
    QStringLiteral("review"), QStringLiteral("lcd"), QStringLiteral("teletext"), QStringLiteral("window"),
    QStringLiteral("dusk"), QStringLiteral("ocean"), QStringLiteral("lyric-sheet"), QStringLiteral("subtitle"),
    QStringLiteral("lower-third"),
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
    QT_TRANSLATE_NOOP("Templates", "Card"),
    QT_TRANSLATE_NOOP("Templates", "The album cover, with the title and the buttons beside it on the cover's own dark color."),
    QT_TRANSLATE_NOOP("Templates", "Bar"),
    QT_TRANSLATE_NOOP("Templates", "A thin strip for the edge of the screen; the line along its foot is the time."),
    QT_TRANSLATE_NOOP("Templates", "Cover"),
    QT_TRANSLATE_NOOP("Templates", "The album cover and a thin line for the time; the title and the buttons come up under the mouse."),
    QT_TRANSLATE_NOOP("Templates", "Controls"),
    QT_TRANSLATE_NOOP("Templates", "Every control on one grid: time and volume are squares that fill up."),
    QT_TRANSLATE_NOOP("Templates", "Spine"),
    QT_TRANSLATE_NOOP("Templates", "The spine of the album on a shelf, in the color of its cover, worn at the edges."),
    QT_TRANSLATE_NOOP("Templates", "Flip clock"),
    QT_TRANSLATE_NOOP("Templates", "A flip clock for the desk, with the song on the plate below the hour."),
    QT_TRANSLATE_NOOP("Templates", "Poster"),
    QT_TRANSLATE_NOOP("Templates", "The title fills a gig poster in the album's colors."),
    QT_TRANSLATE_NOOP("Templates", "Cassette"),
    QT_TRANSLATE_NOOP("Templates", "The song is written on the label by hand, and the tape winds from one reel to the other as it plays."),
    QT_TRANSLATE_NOOP("Templates", "FM tuner"),
    QT_TRANSLATE_NOOP("Templates", "The dial turns as the song plays, and the album cover sits in the middle of it."),
    QT_TRANSLATE_NOOP("Templates", "VU meters"),
    QT_TRANSLATE_NOOP("Templates", "Two meters show how loud the left and right channels are, with the song printed below them."),
    QT_TRANSLATE_NOOP("Templates", "Cassette deck"),
    QT_TRANSLATE_NOOP("Templates", "The album cover sits behind the glass of the deck's door, and the slider follows the song."),
    QT_TRANSLATE_NOOP("Templates", "Turntable"),
    QT_TRANSLATE_NOOP("Templates", "The album cover is the record's label, and the arm crosses the record as the song plays."),
    QT_TRANSLATE_NOOP("Templates", "Record sleeve"),
    QT_TRANSLATE_NOOP("Templates", "The album on a walnut stand, with the record half out and turning while music plays; on pause it slides back in."),
    QT_TRANSLATE_NOOP("Templates", "Chat Noir"),
    QT_TRANSLATE_NOOP("Templates", "The line under the cat gets longer as the song plays; when it stops, the cat closes its eyes."),
    QT_TRANSLATE_NOOP("Templates", "Cat at the window"),
    QT_TRANSLATE_NOOP("Templates", "A woodblock print by Hiroshige; the geese cross its sky as the song plays."),
    QT_TRANSLATE_NOOP("Templates", "Museum"),
    QT_TRANSLATE_NOOP("Templates", "The album cover in a carved frame, with the song on the wall label."),
    QT_TRANSLATE_NOOP("Templates", "The Review"),
    QT_TRANSLATE_NOOP("Templates", "A front page with the song as the headline and the lyrics as the article."),
    QT_TRANSLATE_NOOP("Templates", "LCD"),
    QT_TRANSLATE_NOOP("Templates", "The cover and the time on the gray-green glass of a pocket organizer from the nineties."),
    QT_TRANSLATE_NOOP("Templates", "Teletext"),
    QT_TRANSLATE_NOOP("Templates", "Page 100 shows the cover in mosaic blocks and the words as they are sung."),
    QT_TRANSLATE_NOOP("Templates", "Window"),
    QT_TRANSLATE_NOOP("Templates", "A desktop program from 1995, with push buttons and a trackbar for seeking."),
    QT_TRANSLATE_NOOP("Templates", "Dusk"),
    QT_TRANSLATE_NOOP("Templates", "Drag the moon across the mountains to move through the song."),
    QT_TRANSLATE_NOOP("Templates", "Ocean"),
    QT_TRANSLATE_NOOP("Templates", "Drag along the horizon to move from daylight through sunset to night."),
    QT_TRANSLATE_NOOP("Templates", "Lyric sheet"),
    QT_TRANSLATE_NOOP("Templates", "A typed page of lyrics; a highlighter follows the words as they are sung."),
    QT_TRANSLATE_NOOP("Templates", "Subtitle"),
    QT_TRANSLATE_NOOP("Templates", "The words appear as film subtitles, with the title and artist when there are no lyrics."),
    QT_TRANSLATE_NOOP("Templates", "Lower third"),
    QT_TRANSLATE_NOOP("Templates", "The caption television puts under a guest, with the artist on a strip in the album's color."),
};

// Layer names used by the built-in templates (loadSkin() shows them in the app's language).
[[maybe_unused]] const char *const kLabels[] = { // words printed on the players: "Previous" on the teletext page
    QT_TRANSLATE_NOOP("Labels", "II"),
    QT_TRANSLATE_NOOP("Labels", "Like"),
    QT_TRANSLATE_NOOP("Labels", "Next"),
    QT_TRANSLATE_NOOP("Labels", "Pause"),
    QT_TRANSLATE_NOOP("Labels", "Play"),
    QT_TRANSLATE_NOOP("Labels", "Previous"),
};
[[maybe_unused]] const char *const kLayerNames[] = {
    QT_TRANSLATE_NOOP("Layers", "AM or PM"),
    QT_TRANSLATE_NOOP("Layers", "Album"),
    QT_TRANSLATE_NOOP("Layers", "Album cover"),
    QT_TRANSLATE_NOOP("Layers", "Arm"),
    QT_TRANSLATE_NOOP("Layers", "Arm's shadow"),
    QT_TRANSLATE_NOOP("Layers", "Article"),
    QT_TRANSLATE_NOOP("Layers", "Artist"),
    QT_TRANSLATE_NOOP("Layers", "Artist initials"),
    QT_TRANSLATE_NOOP("Layers", "Artist strip"),
    QT_TRANSLATE_NOOP("Layers", "Artist, mouse over"),
    QT_TRANSLATE_NOOP("Layers", "Artist, without a cover"),
    QT_TRANSLATE_NOOP("Layers", "Asleep"),
    QT_TRANSLATE_NOOP("Layers", "Asleep while paused"),
    QT_TRANSLATE_NOOP("Layers", "Back ten seconds"),
    QT_TRANSLATE_NOOP("Layers", "Base of the line"),
    QT_TRANSLATE_NOOP("Layers", "Byline"),
    QT_TRANSLATE_NOOP("Layers", "Byline over the article"),
    QT_TRANSLATE_NOOP("Layers", "Caption"),
    QT_TRANSLATE_NOOP("Layers", "Card"),
    QT_TRANSLATE_NOOP("Layers", "Case and glass"),
    QT_TRANSLATE_NOOP("Layers", "Clock"),
    QT_TRANSLATE_NOOP("Layers", "Close"),
    QT_TRANSLATE_NOOP("Layers", "Clouds"),
    QT_TRANSLATE_NOOP("Layers", "Column rule"),
    QT_TRANSLATE_NOOP("Layers", "Control plate"),
    QT_TRANSLATE_NOOP("Layers", "Counter"),
    QT_TRANSLATE_NOOP("Layers", "Cover"),
    QT_TRANSLATE_NOOP("Layers", "Dashes"),
    QT_TRANSLATE_NOOP("Layers", "Date"),
    QT_TRANSLATE_NOOP("Layers", "Day clouds"),
    QT_TRANSLATE_NOOP("Layers", "Day sky"),
    QT_TRANSLATE_NOOP("Layers", "Day water"),
    QT_TRANSLATE_NOOP("Layers", "Dial"),
    QT_TRANSLATE_NOOP("Layers", "Double rule, above"),
    QT_TRANSLATE_NOOP("Layers", "Double rule, below"),
    QT_TRANSLATE_NOOP("Layers", "Duration"),
    QT_TRANSLATE_NOOP("Layers", "Edge"),
    QT_TRANSLATE_NOOP("Layers", "Firs"),
    QT_TRANSLATE_NOOP("Layers", "Forest"),
    QT_TRANSLATE_NOOP("Layers", "Forward ten seconds"),
    QT_TRANSLATE_NOOP("Layers", "Frame"),
    QT_TRANSLATE_NOOP("Layers", "Front"),
    QT_TRANSLATE_NOOP("Layers", "Gap"),
    QT_TRANSLATE_NOOP("Layers", "Gap, light ink"),
    QT_TRANSLATE_NOOP("Layers", "Geese"),
    QT_TRANSLATE_NOOP("Layers", "Grain and light"),
    QT_TRANSLATE_NOOP("Layers", "Handle"),
    QT_TRANSLATE_NOOP("Layers", "Headline"),
    QT_TRANSLATE_NOOP("Layers", "Headline over the article"),
    QT_TRANSLATE_NOOP("Layers", "Highlighter"),
    QT_TRANSLATE_NOOP("Layers", "Highlighter and handle"),
    QT_TRANSLATE_NOOP("Layers", "Hinges"),
    QT_TRANSLATE_NOOP("Layers", "Horizon"),
    QT_TRANSLATE_NOOP("Layers", "Horizon line"),
    QT_TRANSLATE_NOOP("Layers", "Horizon mark"),
    QT_TRANSLATE_NOOP("Layers", "Hours"),
    QT_TRANSLATE_NOOP("Layers", "Housing"),
    QT_TRANSLATE_NOOP("Layers", "Inlaid line"),
    QT_TRANSLATE_NOOP("Layers", "Knob cap"),
    QT_TRANSLATE_NOOP("Layers", "Knob ring"),
    QT_TRANSLATE_NOOP("Layers", "Label"),
    QT_TRANSLATE_NOOP("Layers", "Label's print"),
    QT_TRANSLATE_NOOP("Layers", "Lamp"),
    QT_TRANSLATE_NOOP("Layers", "Lamp, off"),
    QT_TRANSLATE_NOOP("Layers", "Left dial, lamp off"),
    QT_TRANSLATE_NOOP("Layers", "Left dial, lamp on"),
    QT_TRANSLATE_NOOP("Layers", "Left hub"),
    QT_TRANSLATE_NOOP("Layers", "Left meter"),
    QT_TRANSLATE_NOOP("Layers", "Left needle"),
    QT_TRANSLATE_NOOP("Layers", "Left needle's shadow"),
    QT_TRANSLATE_NOOP("Layers", "Length"),
    QT_TRANSLATE_NOOP("Layers", "Length, mouse over"),
    QT_TRANSLATE_NOOP("Layers", "Light"),
    QT_TRANSLATE_NOOP("Layers", "Light ink"),
    QT_TRANSLATE_NOOP("Layers", "Like"),
    QT_TRANSLATE_NOOP("Layers", "Like key"),
    QT_TRANSLATE_NOOP("Layers", "Line"),
    QT_TRANSLATE_NOOP("Layers", "Line above the time"),
    QT_TRANSLATE_NOOP("Layers", "Line and handle"),
    QT_TRANSLATE_NOOP("Layers", "Line below the time"),
    QT_TRANSLATE_NOOP("Layers", "Line beside the cover"),
    QT_TRANSLATE_NOOP("Layers", "Line beside the like button"),
    QT_TRANSLATE_NOOP("Layers", "Line beside the speaker"),
    QT_TRANSLATE_NOOP("Layers", "Line so far"),
    QT_TRANSLATE_NOOP("Layers", "Lyrics"),
    QT_TRANSLATE_NOOP("Layers", "Minimize"),
    QT_TRANSLATE_NOOP("Layers", "Minutes"),
    QT_TRANSLATE_NOOP("Layers", "Moon"),
    QT_TRANSLATE_NOOP("Layers", "Moon path"),
    QT_TRANSLATE_NOOP("Layers", "Mosaic"),
    QT_TRANSLATE_NOOP("Layers", "Mosaic rule"),
    QT_TRANSLATE_NOOP("Layers", "Mute"),
    QT_TRANSLATE_NOOP("Layers", "Name of the paper"),
    QT_TRANSLATE_NOOP("Layers", "Next"),
    QT_TRANSLATE_NOOP("Layers", "Next key"),
    QT_TRANSLATE_NOOP("Layers", "Night clouds"),
    QT_TRANSLATE_NOOP("Layers", "Night sky"),
    QT_TRANSLATE_NOOP("Layers", "Night water"),
    QT_TRANSLATE_NOOP("Layers", "Page"),
    QT_TRANSLATE_NOOP("Layers", "Painting"),
    QT_TRANSLATE_NOOP("Layers", "Paper"),
    QT_TRANSLATE_NOOP("Layers", "Pause"),
    QT_TRANSLATE_NOOP("Layers", "Paused"),
    QT_TRANSLATE_NOOP("Layers", "Paused, second bar"),
    QT_TRANSLATE_NOOP("Layers", "Photograph"),
    QT_TRANSLATE_NOOP("Layers", "Pin"),
    QT_TRANSLATE_NOOP("Layers", "Play"),
    QT_TRANSLATE_NOOP("Layers", "Play / pause"),
    QT_TRANSLATE_NOOP("Layers", "Play key"),
    QT_TRANSLATE_NOOP("Layers", "Play, while paused"),
    QT_TRANSLATE_NOOP("Layers", "Playing"),
    QT_TRANSLATE_NOOP("Layers", "Position"),
    QT_TRANSLATE_NOOP("Layers", "Position, mouse over"),
    QT_TRANSLATE_NOOP("Layers", "Poster"),
    QT_TRANSLATE_NOOP("Layers", "Previous"),
    QT_TRANSLATE_NOOP("Layers", "Previous key"),
    QT_TRANSLATE_NOOP("Layers", "Print"),
    QT_TRANSLATE_NOOP("Layers", "Printed board"),
    QT_TRANSLATE_NOOP("Layers", "Progress"),
    QT_TRANSLATE_NOOP("Layers", "Record"),
    QT_TRANSLATE_NOOP("Layers", "Repeat"),
    QT_TRANSLATE_NOOP("Layers", "Ribbon"),
    QT_TRANSLATE_NOOP("Layers", "Ridge"),
    QT_TRANSLATE_NOOP("Layers", "Right dial, lamp off"),
    QT_TRANSLATE_NOOP("Layers", "Right dial, lamp on"),
    QT_TRANSLATE_NOOP("Layers", "Right hub"),
    QT_TRANSLATE_NOOP("Layers", "Right meter"),
    QT_TRANSLATE_NOOP("Layers", "Right needle"),
    QT_TRANSLATE_NOOP("Layers", "Right needle's shadow"),
    QT_TRANSLATE_NOOP("Layers", "Ring"),
    QT_TRANSLATE_NOOP("Layers", "Row gap"),
    QT_TRANSLATE_NOOP("Layers", "Rule and handle"),
    QT_TRANSLATE_NOOP("Layers", "Rule filling up"),
    QT_TRANSLATE_NOOP("Layers", "Rule over the length"),
    QT_TRANSLATE_NOOP("Layers", "Rule under the artist"),
    QT_TRANSLATE_NOOP("Layers", "Rule under the date"),
    QT_TRANSLATE_NOOP("Layers", "Screen"),
    QT_TRANSLATE_NOOP("Layers", "Seal, while paused"),
    QT_TRANSLATE_NOOP("Layers", "Seek"),
    QT_TRANSLATE_NOOP("Layers", "Seek handle"),
    QT_TRANSLATE_NOOP("Layers", "Seek line"),
    QT_TRANSLATE_NOOP("Layers", "Seek, invisible"),
    QT_TRANSLATE_NOOP("Layers", "Shade"),
    QT_TRANSLATE_NOOP("Layers", "Shell"),
    QT_TRANSLATE_NOOP("Layers", "Shuffle"),
    QT_TRANSLATE_NOOP("Layers", "Sky"),
    QT_TRANSLATE_NOOP("Layers", "Sleeve's shadow"),
    QT_TRANSLATE_NOOP("Layers", "Slider"),
    QT_TRANSLATE_NOOP("Layers", "Speaker"),
    QT_TRANSLATE_NOOP("Layers", "Stamp, its border"),
    QT_TRANSLATE_NOOP("Layers", "Stamp, paused"),
    QT_TRANSLATE_NOOP("Layers", "Stand"),
    QT_TRANSLATE_NOOP("Layers", "Status"),
    QT_TRANSLATE_NOOP("Layers", "Stereo lamp"),
    QT_TRANSLATE_NOOP("Layers", "Stereo lamp, off"),
    QT_TRANSLATE_NOOP("Layers", "Strip"),
    QT_TRANSLATE_NOOP("Layers", "Subtitle"),
    QT_TRANSLATE_NOOP("Layers", "Summit"),
    QT_TRANSLATE_NOOP("Layers", "Sunset clouds"),
    QT_TRANSLATE_NOOP("Layers", "Sunset sky"),
    QT_TRANSLATE_NOOP("Layers", "Sunset water"),
    QT_TRANSLATE_NOOP("Layers", "Tape left to play"),
    QT_TRANSLATE_NOOP("Layers", "Tape path"),
    QT_TRANSLATE_NOOP("Layers", "Tape played"),
    QT_TRANSLATE_NOOP("Layers", "Thumb"),
    QT_TRANSLATE_NOOP("Layers", "Time"),
    QT_TRANSLATE_NOOP("Layers", "Time mark"),
    QT_TRANSLATE_NOOP("Layers", "Time so far"),
    QT_TRANSLATE_NOOP("Layers", "Time, color"),
    QT_TRANSLATE_NOOP("Layers", "Time, mouse over"),
    QT_TRANSLATE_NOOP("Layers", "Times"),
    QT_TRANSLATE_NOOP("Layers", "Times, mouse over"),
    QT_TRANSLATE_NOOP("Layers", "Title"),
    QT_TRANSLATE_NOOP("Layers", "Title initials"),
    QT_TRANSLATE_NOOP("Layers", "Title on one line"),
    QT_TRANSLATE_NOOP("Layers", "Title without lyrics"),
    QT_TRANSLATE_NOOP("Layers", "Title, mouse over"),
    QT_TRANSLATE_NOOP("Layers", "Title, without a cover"),
    QT_TRANSLATE_NOOP("Layers", "Trackbar"),
    QT_TRANSLATE_NOOP("Layers", "Turntable"),
    QT_TRANSLATE_NOOP("Layers", "Volume"),
    QT_TRANSLATE_NOOP("Layers", "Volume down"),
    QT_TRANSLATE_NOOP("Layers", "Volume mark"),
    QT_TRANSLATE_NOOP("Layers", "Volume up"),
    QT_TRANSLATE_NOOP("Layers", "Volume, color"),
    QT_TRANSLATE_NOOP("Layers", "Wear"),
    QT_TRANSLATE_NOOP("Layers", "Window"),
    QT_TRANSLATE_NOOP("Layers", "Window bars"),
    QT_TRANSLATE_NOOP("Layers", "With"),
    QT_TRANSLATE_NOOP("Layers", "Without a cover"),
    QT_TRANSLATE_NOOP("Layers", "Words"),
    QT_TRANSLATE_NOOP("Layers", "Worn ink"),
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
    static const QRegularExpression device(QStringLiteral("^(con|prn|aux|nul|com[1-9]|lpt[1-9])$"));
    if (device.match(out).hasMatch())
        out.prepend(QStringLiteral("player-"));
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
            {QStringLiteral("outlineWidth"), {0, 8}}, {QStringLiteral("shadowX"), {-400, 400}}, {QStringLiteral("shadowY"), {-400, 400}}}},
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

// When the file at this place last became another one: a copy put over it can keep both its size and
// its date.
qint64 changeOf(const QFileInfo &fi)
{
#ifdef Q_OS_WIN
    // (Qt answers with the date of the contents here)
    FILE_BASIC_INFO info{};
    const HANDLE file = CreateFileW(reinterpret_cast<LPCWSTR>(QDir::toNativeSeparators(fi.absoluteFilePath()).utf16()), FILE_READ_ATTRIBUTES,
                                    FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING, 0, nullptr);
    if (file != INVALID_HANDLE_VALUE) {
        if (!GetFileInformationByHandleEx(file, FileBasicInfo, &info, sizeof info))
            info = {};
        CloseHandle(file);
    }
    return info.ChangeTime.QuadPart;
#else
    return fi.metadataChangeTime().toMSecsSinceEpoch();
#endif
}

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

SkinManager::~SkinManager()
{
    if (s_instance == this)
        s_instance = nullptr;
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
    // Watch the chosen file itself: an in-place edit needn't change the folder. An
    // atomic replacement drops the watch, so put it back after the folder settles.
    auto watchActive = [this] {
        const QString path = pathFor(m_active);
        for (const auto &old : m_watcher.files())
            if (old != path)
                m_watcher.removePath(old);
        if (!isBuiltin(m_active) && !m_watcher.files().contains(path) && QFile::exists(path))
            m_watcher.addPath(path);
    };
    connect(this, &SkinManager::activeSkinIdChanged, this, watchActive);
    connect(&m_watchDebounce, &QTimer::timeout, this, watchActive);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this](const QString &path) {
        if (path != pathFor(m_active))
            return;
        m_watchDebounce.start();
        connect(&m_watchDebounce, &QTimer::timeout, this, &SkinManager::activeFileChanged,
                Qt::ConnectionType(Qt::UniqueConnection | Qt::SingleShotConnection));
    });
    watchActive();
    normalizeFolder();
    cleanAssetCache();
}

// Images and fonts unpacked from players (assetUrl) that no player has asked for in a month.
// They come back by themselves if a player needs them again.
void SkinManager::cleanAssetCache() const
{
    static const QRegularExpression ours(QStringLiteral("^(still-)?[a-f0-9]{40}\\."));
    const QDateTime old = QDateTime::currentDateTime().addDays(-30);
    for (const auto &fi : QDir(m_cacheDir).entryInfoList(QDir::Files)) {
        if (fi.lastModified() < old && ours.match(fi.fileName()).hasMatch())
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
    const QString now = current(id);
    if (now == m_active || !exists(now))
        return;
    m_active = now;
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
    // QSaveFile follows a link even when its destination doesn't exist yet.
    for (int i = 2; QFile::exists(pathFor(id)) || QFileInfo(pathFor(id)).isSymLink(); ++i)
        id = base + QLatin1Char('-') + QString::number(i);
    return id;
}

// The part of a player's canvas its layers can ever get to: the rest stays empty at any moment.
static QRectF reachOf(const QJsonObject &skin)
{
    auto group = [](const QJsonObject &e, const char *name, const char *what) { // {} = it does nothing
        const QJsonObject o = e.value(QLatin1String(name)).toObject();
        const QString kind = o.value(QLatin1String(what)).toString();
        return kind.isEmpty() || kind == QLatin1String("none") ? QJsonObject() : o;
    };
    auto number = [](const QJsonObject &o, const char *name, double other = 0) { return o.value(QLatin1String(name)).toDouble(other); };
    QRectF all;
    for (const auto &v : skin.value(QStringLiteral("elements")).toArray()) {
        const QJsonObject e = v.toObject(), anim = group(e, "anim", "type"), follow = group(e, "follow", "source");
        if (!e.value(QStringLiteral("visible")).toBool(true))
            continue;
        QRectF box(number(e, "x"), number(e, "y"), number(e, "w"), number(e, "h"));
        const double size = std::max(1.0, number(follow, "size", 1));
        if (number(e, "rotation") != 0 || number(follow, "turn") != 0 || size > 1 || !anim.isEmpty()) {
            // It may point any way: a circle around the point it turns on (see ElementHost).
            const QString type = anim.value(QStringLiteral("type")).toString();
            const double usual = type == QLatin1String("sway") ? 1 : type == QLatin1String("swing") ? 0 : 0.5;
            const double px = number(follow, "originX", 0.5), py = number(follow, "originY", usual);
            const double around = size * std::hypot(box.width() * std::max(std::abs(px), std::abs(1 - px)), box.height() * std::max(std::abs(py), std::abs(1 - py)));
            const QPointF pivot(box.x() + box.width() * px, box.y() + box.height() * py);
            box = QRectF(pivot.x() - around, pivot.y() - around, 2 * around, 2 * around);
        }
        all |= box | box.translated(number(follow, "x"), number(follow, "y"));
    }
    const QJsonObject canvas = skin.value(QStringLiteral("canvas")).toObject();
    const QRectF whole(0, 0, number(canvas, "width"), number(canvas, "height"));
    all &= whole;
    return all.isEmpty() ? whole : all;
}

QVariantList SkinManager::listSkins() const
{
    QVariantList builtins, user;
    QSet<QString> seen;
    auto read = [&](const QString &id, const QFileInfo &fi, bool builtin) {
        const QString path = fi.filePath();
        seen.insert(path);
        Listed &cached = m_listed[path];
        const qint64 changed = builtin ? 0 : changeOf(fi);
        if (cached.size != fi.size() || cached.modified != fi.lastModified() || cached.changed != changed) {
            cached = {};
            cached.modified = fi.lastModified();
            cached.changed = changed;
            cached.size = fi.size();
            QFile f(path);
            if (!f.open(QIODevice::ReadOnly) || f.size() > kMaxSkinBytes)
                return;
            const auto bytes = f.readAll();
            auto obj = QJsonDocument::fromJson(bytes).object();
            if (!validate(obj).isEmpty())
                return;
            if (!builtin)
                cached.stamp = QString::fromLatin1(QCryptographicHash::hash(bytes, QCryptographicHash::Sha1).toHex());
            cached.meta = obj.value(QStringLiteral("meta")).toObject();
            cached.width = obj.value(QStringLiteral("canvas")).toObject().value(QStringLiteral("width")).toDouble();
            cached.height = obj.value(QStringLiteral("canvas")).toObject().value(QStringLiteral("height")).toDouble();
            cached.reach = reachOf(obj);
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
            {QStringLiteral("reach"), cached.reach},
            {QStringLiteral("builtin"), builtin},
            {QStringLiteral("favorite"), m_favorites.contains(id)},
            {QStringLiteral("active"), id == m_active},
            {QStringLiteral("stamp"), cached.stamp}, // another one = it was changed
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

QString SkinManager::loadSkin(const QString &id, const QString &stamp) const
{
    QFile f(pathFor(id));
    if (pathFor(id).isEmpty() || !f.open(QIODevice::ReadOnly) || f.size() > kMaxSkinBytes)
        return {};
    const auto bytes = f.readAll();
    // The gallery may still be asking for the previous file while a refresh is pending.
    if (!stamp.isEmpty() && QCryptographicHash::hash(bytes, QCryptographicHash::Sha1).toHex() != stamp.toLatin1())
        return {};
    auto obj = QJsonDocument::fromJson(bytes).object();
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
            QJsonObject props = el.value(QStringLiteral("props")).toObject();
            const QString words = props.value(QStringLiteral("text")).toString();
            if (!words.isEmpty() && !words.contains(QLatin1Char('{'))) { // printed on the player: "Previous", "Next"
                props[QStringLiteral("text")] = QCoreApplication::translate("Labels", words.toUtf8().constData());
                el[QStringLiteral("props")] = props;
            }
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
        saveFavorites();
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
    if (!writePlayer(pathFor(id), obj, &m_saveError))
        return {};
    m_listed.remove(pathFor(id)); // two saves in the same millisecond
    return id;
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
        saveFavorites();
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
    if (!path.endsWith(kExtension, Qt::CaseInsensitive))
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
    QStringList saved, added;
    for (const auto &obj : std::as_const(players)) {
        bool isNew = false;
        const QString id = writeSkin(obj, &isNew);
        if (id.isEmpty()) { // (a full disk…)
            for (const auto &a : std::as_const(added))
                QFile::remove(pathFor(a));
            return fail(m_saveError.isEmpty() ? tr("Could not save the imported player") : m_saveError);
        }
        if (firstId.isEmpty()) {
            firstId = id;
            firstName = obj.value(QStringLiteral("meta")).toObject().value(QStringLiteral("name")).toString();
        }
        if (isNew)
            added << id;
        saved << id;
    }
    bool starred = false;
    for (const auto &id : std::as_const(added)) {
        if (m_favorites.contains(id))
            continue;
        m_favorites << id;
        starred = true;
    }
    if (starred) {
        saveFavorites();
        emit favoritesChanged();
    }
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
        if (clean.size() >= 300)
            return tr("Too many elements (max. 300)");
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
        if (el.value(QStringLiteral("follow")).isObject()) {
            static const QStringList sources = {QStringLiteral("none"), QStringLiteral("position"), QStringLiteral("playing"),
                                                QStringLiteral("volume"), QStringLiteral("vu"), QStringLiteral("vuLeft"), QStringLiteral("vuRight")};
            auto follow = clampNumbers(el.value(QStringLiteral("follow")).toObject(), QStringLiteral("follow"));
            if (!sources.contains(follow.value(QStringLiteral("source")).toString()))
                follow.remove(QStringLiteral("source"));
            el[QStringLiteral("follow")] = follow;
        } else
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
    double area = 0; // each layer with an effect takes a picture of its size in the memory of the graphics card
    for (const auto &v : std::as_const(clean))
        area += v.toObject().value(QStringLiteral("w")).toDouble() * v.toObject().value(QStringLiteral("h")).toDouble();
    if (area > 2e8) // (a hundred layers the size of a Full HD screen)
        return tr("The elements of this player are too large");
    skin[QStringLiteral("elements")] = clean;

    QJsonObject assets;
    QHash<QString, QString> shorter; // the names that had to be cut, and what they became
    const auto rawAssets = skin.value(QStringLiteral("assets")).toObject();
    for (auto it = rawAssets.begin(); it != rawAssets.end(); ++it) {
        const QString data = it.value().toString();
        const QString mime = data.mid(5, data.indexOf(QLatin1Char(';')) - 5);
        if (data.startsWith(QStringLiteral("data:")) && data.contains(QStringLiteral(";base64,")) && isAllowedAssetMime(mime)
            && data.size() < kMaxAssetBytes * 4 / 3 + 200 && !it.key().contains(QLatin1Char('/'))) {
            QString name = it.key().left(kMaxAssetName);
            for (int n = 2; name != it.key() && (assets.contains(name) || rawAssets.contains(name)); ++n)
                name = QString::number(n) + QLatin1Char('-') + it.key().left(kMaxAssetName - 10);
            if (name != it.key())
                shorter.insert(it.key(), name);
            assets.insert(name, data);
        }
    }
    skin[QStringLiteral("assets")] = assets;
    // The layers go on finding them. (Version 1.4 cut the names when saving and forgot the
    // layers: there the picture is under the first 120 characters of what the layer says.)
    static const QLatin1String kRef("asset:");
    bool renamed = false;
    for (qsizetype i = 0; i < clean.size(); ++i) {
        QJsonObject el = clean.at(i).toObject(), props = el.value(QStringLiteral("props")).toObject();
        bool here = false;
        for (auto it = props.begin(); it != props.end(); ++it) {
            const QString ref = it.value().toString();
            if (ref.size() <= kRef.size() + kMaxAssetName || !ref.startsWith(kRef))
                continue;
            const QString full = ref.mid(kRef.size()), name = shorter.value(full, full.left(kMaxAssetName));
            if (!assets.contains(name))
                continue;
            it.value() = kRef + name;
            here = true;
        }
        if (here) {
            el[QStringLiteral("props")] = props;
            clean[i] = el;
            renamed = true;
        }
    }
    if (renamed)
        skin[QStringLiteral("elements")] = clean;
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

    const QString name = key + QLatin1Char('.') + extensionForMime(mime);
    QString path = m_cacheDir + QLatin1Char('/') + name;
    if (QFile f(path); f.exists()) {
        // Still in use: the cache cleanup (a month without use) leaves it alone.
        if (f.open(QIODevice::Append))
            f.setFileTime(QDateTime::currentDateTime(), QFileDevice::FileModificationTime);
    } else {
        QDir().mkpath(m_cacheDir);
        const QByteArray data = QByteArray::fromBase64(dataUri.mid(comma + 1).toLatin1());
        // (a half-written image would stay in the cache, broken, under its final name)
        if (!writeAtomically(path, data)) {
            // A full disk, or a folder that isn't ours: until the app closes, the temporary one does.
            if (!m_spareDir)
                m_spareDir = std::make_unique<QTemporaryDir>();
            path = m_spareDir->filePath(name);
            if (!m_spareDir->isValid() || !writeAtomically(path, data))
                return {};
        }
    }
    const QUrl url = QUrl::fromLocalFile(path);
    m_assetCache.insert(key, url);
    return url;
}

// ---- still pictures for the gallery ----

QString SkinManager::stillPath(const QString &id, const QString &look, const QSizeF &size, qreal ratio, const QString &stamp) const
{
    // A new version of the app may draw the same player another way.
    static const QString app = [] {
        const QFileInfo fi(QCoreApplication::applicationFilePath());
        return QStringLiteral("%1/%2/%3").arg(QCoreApplication::applicationVersion()).arg(fi.size()).arg(fi.lastModified().toMSecsSinceEpoch());
    }();
    // Keep the version that sat for the picture, even if the file has changed since.
    const QString what = QStringLiteral("%1|%2|%3|%4|%5x%6@%7").arg(app, id, stamp, look).arg(size.width()).arg(size.height()).arg(ratio);
    return m_cacheDir + QStringLiteral("/still-") + QString::fromLatin1(QCryptographicHash::hash(what.toUtf8(), QCryptographicHash::Sha1).toHex())
        + QStringLiteral(".png");
}

QVariantMap SkinManager::still(const QString &id, const QString &look, const QSizeF &size, qreal ratio) const
{
    const QString path = stillPath(id, look, size, ratio, m_listed.value(pathFor(id)).stamp);
    QImageReader reader(path);
    const QStringList edges = reader.text(QStringLiteral("edges")).split(QLatin1Char(' '));
    if (edges.size() != 4)
        return {};
    // Still in use: the cache cleanup (a month without use) leaves it alone.
    if (QFile f(path); QFileInfo(path).lastModified() < QDateTime::currentDateTime().addDays(-7) && f.open(QIODevice::Append))
        f.setFileTime(QDateTime::currentDateTime(), QFileDevice::FileModificationTime);
    return {{QStringLiteral("url"), QUrl::fromLocalFile(path)}, {QStringLiteral("left"), edges[0].toDouble()}, {QStringLiteral("top"), edges[1].toDouble()},
            {QStringLiteral("right"), edges[2].toDouble()}, {QStringLiteral("foot"), edges[3].toDouble()}};
}

QSize SkinManager::grabSize(const QSizeF &size, qreal ratio) const
{
    const qreal k = ratio / m_grabExcess.value(ratio, 1);
    return QSize(std::max(1, qRound(size.width() * k)), std::max(1, qRound(size.height() * k)));
}

QVariantMap SkinManager::keepStill(const QString &id, const QString &look, const QSizeF &size, qreal ratio, QObject *grab, const QString &stamp)
{
    const auto *shot = qobject_cast<QQuickItemGrabResult *>(grab);
    QImage img = shot ? shot->image().convertToFormat(QImage::Format_ARGB32_Premultiplied) : QImage();
    if (img.isNull() || ratio <= 0 || size.isEmpty())
        return {};
    if (std::abs(img.width() - size.width() * ratio) > 1 && !m_grabExcess.contains(ratio)) {
        m_grabExcess.insert(ratio, img.width() / (size.width() * ratio));
        return {{QStringLiteral("again"), true}};
    }
    int left = img.width(), top = img.height(), right = img.width(), foot = img.height();
    for (int y = 0; y < img.height(); ++y) {
        const auto *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        int a = 0, b = img.width() - 1;
        while (a <= b && qAlpha(line[a]) < 100) // (less than that is a shadow, or nothing)
            ++a;
        if (a > b)
            continue;
        while (qAlpha(line[b]) < 100)
            --b;
        left = std::min(left, a);
        top = std::min(top, y);
        right = std::min(right, img.width() - 1 - b);
        foot = img.height() - 1 - y;
    }
    if (left == img.width()) // nothing to be seen at the moment
        left = top = right = foot = 0;
    QStringList edges;
    for (const int px : {left, top, right, foot})
        edges << QString::number(std::round(px / ratio));
    const QVariantMap found{{QStringLiteral("url"), shot->url()}, {QStringLiteral("left"), edges[0].toDouble()}, {QStringLiteral("top"), edges[1].toDouble()},
                            {QStringLiteral("right"), edges[2].toDouble()}, {QStringLiteral("foot"), edges[3].toDouble()}};
    img.setText(QStringLiteral("edges"), edges.join(QLatin1Char(' ')));
    // Writing it can wait: this time the picture is shown from memory.
    QThreadPool::globalInstance()->start([img, path = stillPath(id, look, size, ratio, stamp)] {
        QDir().mkpath(QFileInfo(path).path());
        QByteArray png;
        QBuffer buffer(&png);
        buffer.open(QIODevice::WriteOnly);
        if (img.save(&buffer, "PNG"))
            writeAtomically(path, png);
    });
    return found;
}

void SkinManager::openSkinsFolder() const { QDesktopServices::openUrl(QUrl::fromLocalFile(m_dir)); }

// A player that is gone keeps its name here (the gallery shows the one in its place): whoever goes
// back to an older version finds their stars again.
void SkinManager::saveFavorites() const
{
    QSettings s;
    const QString key = QStringLiteral("skin/favorites");
    QStringList stored;
    QSet<QString> seen;
    for (const auto &id : s.value(key).toStringList()) {
        const QString now = current(id);
        if (m_favorites.contains(now)) {
            stored << id;
            seen.insert(now);
        }
    }
    for (const auto &id : m_favorites) {
        if (!seen.contains(id))
            stored << id;
    }
    s.setValue(key, stored);
}

void SkinManager::setFavorite(const QString &id, bool on)
{
    if (on == m_favorites.contains(id) || (on && !exists(id)))
        return;
    if (on)
        m_favorites << id;
    else
        m_favorites.removeAll(id);
    saveFavorites();
    emit favoritesChanged();
    emit skinsChanged();
}
