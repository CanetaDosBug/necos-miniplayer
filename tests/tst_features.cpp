// Lyrics (LRC parsing, line choice, LRCLIB answers, the cache), the streaming files, the
// auto-switch rules, the update check's version comparison, template packs and the language
// the app starts in.
#include "autoswitch.h"
#include "localization.h"
#include "lyrics.h"
#include "necopack.h"
#include "singleinstance.h"
#include "platform/smtc.h"
#include "skinmanager.h"
#include "streamshare.h"
#include "updatechecker.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QScopeGuard>
#include <QSettings>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QtEndian>
#include <QtTest>
#ifndef Q_OS_WIN
#include <unistd.h>
#endif

namespace {
QJsonObject player(const QString &name)
{
    QJsonObject frame{{"type", "frame"}, {"x", 10}, {"y", 10}, {"w", 100}, {"h", 50}, {"props", QJsonObject{{"shape", "rect"}}}};
    return QJsonObject{{"format", "necos-miniplayer-skin"}, {"version", 2}, {"meta", QJsonObject{{"name", name}}},
                       {"canvas", QJsonObject{{"width", 300}, {"height", 120}}}, {"elements", QJsonArray{frame}}};
}

// A ZIP made here: stored or deflated (qCompress is zlib: its deflate stream sits between a
// 2-byte header and a 4-byte checksum, after Qt's own 4-byte length).
struct ZipFile {
    QString name;
    QByteArray data;
    bool deflate = true;
};
QByteArray makeZip(const QList<ZipFile> &files)
{
    QByteArray out, central;
    auto le16 = [](QByteArray &b, quint16 v) { b.append(char(v & 0xff)).append(char(v >> 8)); };
    auto le32 = [&](QByteArray &b, quint32 v) { le16(b, quint16(v & 0xffff)); le16(b, quint16(v >> 16)); };
    for (const auto &f : files) {
        const QByteArray z = qCompress(f.data, 9);
        const QByteArray body = f.deflate ? z.mid(6, z.size() - 10) : f.data;
        const QByteArray name = f.name.toUtf8();
        const quint32 crc = NecoPack::crc32(f.data), offset = quint32(out.size());
        auto header = [&](QByteArray &b, bool centralDir) {
            le32(b, centralDir ? 0x02014b50 : 0x04034b50);
            if (centralDir)
                le16(b, 20);
            le16(b, 20);
            le16(b, 0x0800); // UTF-8 names
            le16(b, f.deflate ? 8 : 0);
            le16(b, 0);
            le16(b, 0);
            le32(b, crc);
            le32(b, quint32(body.size()));
            le32(b, quint32(f.data.size()));
            le16(b, quint16(name.size()));
            le16(b, 0);
            if (centralDir) {
                le16(b, 0);
                le16(b, 0);
                le16(b, 0);
                le32(b, 0);
                le32(b, offset);
            }
            b.append(name);
        };
        header(out, false);
        out.append(body);
        header(central, true);
    }
    const quint32 cdOffset = quint32(out.size());
    out.append(central);
    le32(out, 0x06054b50);
    le16(out, 0);
    le16(out, 0);
    le16(out, quint16(files.size()));
    le16(out, quint16(files.size()));
    le32(out, quint32(central.size()));
    le32(out, cdOffset);
    le16(out, 0);
    return out;
}
} // namespace

class TstFeatures : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test-features"));
        QSettings().clear();
        QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/necos-miniplayer").removeRecursively();
        QDir(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/necos-miniplayer").removeRecursively();
    }

    void windowsCallbacksStopBeforeRevocation()
    {
        QObject receiver;
        Smtc::Gui<QObject> gui(&receiver);
        const auto callback = gui;
        int calls = 0;
        auto deliver = [&](QObject *) { ++calls; };
        callback.post(deliver);
        QCoreApplication::sendPostedEvents(&receiver);
        QCOMPARE(calls, 1);
        callback.post(deliver);
        gui.close();
        callback.post(deliver);
        QCoreApplication::sendPostedEvents(&receiver);
        QCOMPARE(calls, 1);
    }

    void windowsSongRepliesCanArriveOutOfOrder()
    {
        Smtc::Song song;
        TrackInfo a, b;
        a.title = "First";
        b.title = "Second";
        song.request = 1;
        QVERIFY(song.update(1, a));
        song.request = 2;
        song.track.lengthMs = 100000;
        QVERIFY(song.update(2, b));
        QVERIFY(!song.update(1, a));
        QCOMPARE(song.track.title, b.title);
        QCOMPARE(song.track.lengthMs, 100000);
        song.track.artUrl = "cover";
        song.request = 3;
        QVERIFY(song.update(3, b));
        QCOMPARE(song.track.artUrl, QStringLiteral("cover"));
        song = {};
        song.request = 4;
        QVERIFY(!song.update(3, b));
        QCOMPARE(song.track.lengthMs, 0);
        QCOMPARE(Smtc::timelineAge(-1), 0);
        QCOMPARE(Smtc::timelineAge(10000), 10000);
        QCOMPARE(Smtc::timelineAge(6 * 3600 * 1000), 0);
    }

    void windowsTimelineSurvivesClockChange()
    {
        Smtc::Timeline timeline;
        QCOMPARE(timeline.age(10000, 2000, 12000), 2000);
        QVERIFY(timeline.age(10000, 2000, 3612000) < 3000);
        QVERIFY(timeline.age(10000, 2000, 9000) >= 2000);
        QCOMPARE(timeline.age(8000, 3000, 9000), 1000);
    }

    void windowsArtworkCache()
    {
        QTemporaryDir dir;
        const QByteArray data("thumbnail");
        Smtc::Song song;
        song.request = 2;
        QVERIFY(song.updateArt(2, dir.path(), data));
        const QString url = song.track.artUrl;
        QVERIFY(!song.updateArt(1, dir.path(), "previous"));
        QCOMPARE(song.track.artUrl, url);
        QFile file(QUrl(url).toLocalFile());
        QVERIFY(file.resize(1));
        song.track.artUrl.clear();
        QVERIFY(song.updateArt(2, dir.path(), data));
        QCOMPARE(file.size(), data.size());
        QVERIFY(!song.updateArt(2, file.fileName(), data));
        QCOMPARE(song.track.artUrl, url);
        QVERIFY(song.updateArt(2, dir.path(), "unused"));
        const auto other = song.track.artUrl;
        QFile own(dir.filePath("disk.img"));
        QVERIFY(own.open(QIODevice::WriteOnly));
        own.close();
        Smtc::trimArt(dir.path(), {url}, 0);
        QVERIFY(own.exists());
        QVERIFY(file.exists());
        QVERIFY(!QFile::exists(QUrl(other).toLocalFile()));
    }

    // ---------------------------------------------------------------- language
    void languageFollowsTheSystem()
    {
        QCOMPARE(Localization::languageFor({"pt-BR", "en-US"}), QStringLiteral("pt_BR"));
        QCOMPARE(Localization::languageFor({"pt-PT"}), QStringLiteral("pt_BR"));
        QCOMPARE(Localization::languageFor({"en-GB", "pt-BR"}), QStringLiteral("en"));
        QCOMPARE(Localization::languageFor({"de-DE", "pt-BR"}), QStringLiteral("pt_BR")); // the first one the app speaks
        QCOMPARE(Localization::languageFor({"ja-JP"}), QStringLiteral("en"));
        QCOMPARE(Localization::languageFor({}), QStringLiteral("en"));
        // Nothing picked yet: the system's; a pick is kept.
        QSettings().remove("app/language");
        {
            Localization lang(nullptr);
            QCOMPARE(lang.language(), Localization::systemLanguage());
            QVERIFY(!QSettings().contains("app/language")); // following the system isn't a choice
            lang.setLanguage(lang.language() == "en" ? "pt_BR" : "en");
        }
        QVERIFY(QSettings().contains("app/language"));
        QSettings().remove("app/language");
    }

    // ---------------------------------------------------------------- lyrics
    void lrcIsParsed()
    {
        const auto lines = Lyrics::parseLrc(QStringLiteral(
            "[ar:Someone]\n[ti:A song]\n[length: 03:20]\n"
            "[00:12.50]First line\r\n"
            "[00:05.1][01:05.00]  Chorus   twice \n"
            "[00:20.123]<00:20.10>Word <00:21.00>by word\n"
            "[00:30]\n"
            "not a lyric line\n"
            "[1:02:03]Long tag\n"));
        QCOMPARE(lines.size(), 6);
        QCOMPARE(lines[0].ms, 5100);
        QCOMPARE(lines[0].text, QStringLiteral("Chorus twice"));
        QCOMPARE(lines[1].ms, 12500);
        QCOMPARE(lines[2].ms, 20123);
        QCOMPARE(lines[2].text, QStringLiteral("Word by word"));
        QCOMPARE(lines[3].ms, 30000);
        QVERIFY(lines[3].text.isEmpty()); // an instrumental break
        QCOMPARE(lines[4].ms, 62030);     // [1:02:03] = 1 min 2.03 s
        QCOMPARE(lines[5].ms, 65000);
        QCOMPARE(lines[5].text, QStringLiteral("Chorus twice"));

        // [offset:+500]: everything half a second sooner.
        const auto shifted = Lyrics::parseLrc(QStringLiteral("[offset:+500]\n[00:10.00]a\n[00:00.20]b"));
        QCOMPARE(shifted[0].ms, 0);
        QCOMPARE(shifted[1].ms, 9500);
        QVERIFY(Lyrics::parseLrc(QStringLiteral("just words\nno times")).isEmpty());
    }

    // Enhanced LRC: word stamps are kept (both ways of writing them), with where each word is.
    void wordStampsAreKept()
    {
        // "[t]<t>w <t>w <t>": a stamp before every word and one closing the line.
        auto lines = Lyrics::parseLrc(QStringLiteral("[00:10.00]<00:10.00>Hello  <00:10.50>big <00:11.20>world <00:12.00>"));
        QCOMPARE(lines.size(), 1);
        QCOMPARE(lines[0].text, QStringLiteral("Hello big world"));
        QCOMPARE(lines[0].words.size(), 3);
        QCOMPARE(lines[0].words[0].start, 10000);
        QCOMPARE(lines[0].words[1].start, 10500);
        QCOMPARE(lines[0].words[1].charStart, 6);
        QCOMPARE(lines[0].words[1].charLen, 3);
        QCOMPARE(lines[0].words[2].charStart, 10);
        QCOMPARE(lines[0].words[2].end, 12000);
        QCOMPARE(lines[0].endMs, 12000);
        // "[t]w <t>w": the first word starts with the line.
        lines = Lyrics::parseLrc(QStringLiteral("[00:20.00]One <00:20.80>two"));
        QCOMPARE(lines[0].text, QStringLiteral("One two"));
        QCOMPARE(lines[0].words.size(), 2);
        QCOMPARE(lines[0].words[0].start, 20000);
        QCOMPARE(lines[0].words[0].charStart, 0);
        QCOMPARE(lines[0].words[1].start, 20800);
        QCOMPARE(lines[0].words[1].charStart, 4);
        QCOMPARE(lines[0].endMs, -1);
        // A chorus with two stamps: the second time, the words come later by as much.
        lines = Lyrics::parseLrc(QStringLiteral("[00:10.00][01:10.00]<00:10.00>la <00:10.50>la"));
        QCOMPARE(lines.size(), 2);
        QCOMPARE(lines[1].ms, 70000);
        QCOMPARE(lines[1].words[1].start, 70500);
        // [offset:] counts wherever it is, word stamps included.
        lines = Lyrics::parseLrc(QStringLiteral("[00:10.00]<00:10.00>a <00:11.00>b\n[offset:+1000]"));
        QCOMPARE(lines[0].ms, 9000);
        QCOMPARE(lines[0].words[1].start, 10000);
    }

    // When each line's light starts and ends.
    void timelineEndsTheSweepWhereTheSingingEnds()
    {
        const auto lines = Lyrics::parseLrc(QStringLiteral(
            "[00:10.00]Coffee's gone cold\n"           // 3 s until the next line: lit until it
            "[00:13.00]but the screen is still warm\n" // 17 s (a solo after it): an estimate
            "[00:30.00]Rain on the window\n"
            "[00:33.00]\n"                             // an empty line: the singing ends here
            "[00:40.00]Last line"));
        const auto tl = Lyrics::buildTimeline(lines, 200000, 4000);
        QCOMPARE(tl.size(), 7);
        QCOMPARE(tl[0].gap, true); // 10 s before the first line
        QCOMPARE(tl[0].start, 0);
        QCOMPARE(tl[0].end, 10000);
        QCOMPARE(tl[1].text, QStringLiteral("Coffee's gone cold"));
        QCOMPARE(tl[1].sweepEnd, 13000);
        QCOMPARE(tl[1].end, 13000);
        QCOMPARE(tl[2].sweepEnd, 13000 + Lyrics::estimateMs(tl[2].text));
        QVERIFY(tl[2].sweepEnd < 30000);
        QCOMPARE(tl[3].gap, true); // the solo
        QCOMPARE(tl[3].start, tl[2].sweepEnd + 1000);
        QCOMPARE(tl[3].end, 30000);
        QCOMPARE(tl[4].sweepEnd, 33000);
        QCOMPARE(tl[4].end, 33000); // the break after the empty line is a gap item…
        QCOMPARE(tl[5].gap, true);
        QCOMPARE(tl[5].end, 40000);
        QCOMPARE(tl[6].text, QStringLiteral("Last line"));
        // …and the last line lights up for as long as singing it takes, not until the song ends.
        const auto end = Lyrics::buildTimeline(Lyrics::parseLrc(QStringLiteral("[00:40.00]Last line")), 200000);
        QCOMPARE(end.size(), 2);
        QCOMPARE(end[1].sweepEnd, 40000 + Lyrics::estimateMs(QStringLiteral("Last line")));
        QCOMPARE(end[1].end, 200000);
        // Breaks shorter than asked for are not gap items.
        QCOMPARE(Lyrics::buildTimeline(Lyrics::parseLrc(QStringLiteral("[00:03.00]a\n[00:05.00]b")), 0, 4000).size(), 2);
        // Word stamps decide: each word ends where the next starts, the last at the closing stamp.
        const auto words = Lyrics::buildTimeline(Lyrics::parseLrc(QStringLiteral(
            "[00:01.00]<00:01.00>one <00:01.40>two <00:02.00>\n[00:09.00]next")), 0, 4000);
        QCOMPARE(words[0].estimated, false);
        QCOMPARE(words[0].sweepEnd, 2000);
        QCOMPARE(words[0].words[0].end, 1400);
        QCOMPARE(words[0].words[1].end, 2000);
        QCOMPARE(words[1].gap, true);
        QCOMPARE(words[1].start, 2000);
        QCOMPARE(Lyrics::toVariant(words).first().toMap().value("words").toList().size(), 2);
    }

    void lineFollowsThePosition()
    {
        const auto lines = Lyrics::parseLrc(QStringLiteral("[00:05.00]one\n[00:10.00]two\n[00:15.00]three"));
        QCOMPARE(Lyrics::lineAt(lines, 0), -1);
        QCOMPARE(Lyrics::lineAt(lines, 4999), -1);
        QCOMPARE(Lyrics::lineAt(lines, 5000), 0);
        QCOMPARE(Lyrics::lineAt(lines, 9999), 0);
        QCOMPARE(Lyrics::lineAt(lines, 10000), 1);
        QCOMPARE(Lyrics::lineAt(lines, 60000), 2);
        QCOMPARE(Lyrics::lineAt({}, 1000), -1);
    }

    void lrclibAnswersArePicked()
    {
        QString kind;
        // /api/get: one song.
        QCOMPARE(Lyrics::pickFromApi("{\"duration\": 200, \"syncedLyrics\": \"[00:01.00]hi\", \"plainLyrics\": \"hi\"}", 200000, &kind),
                 QStringLiteral("[00:01.00]hi"));
        QCOMPARE(kind, QStringLiteral("synced"));
        QCOMPARE(Lyrics::pickFromApi("{\"duration\": 200, \"syncedLyrics\": null, \"plainLyrics\": \"hi\"}", 200000, &kind), QStringLiteral("hi"));
        QCOMPARE(kind, QStringLiteral("plain"));
        Lyrics::pickFromApi("{\"duration\": 200, \"instrumental\": true}", 200000, &kind);
        QCOMPARE(kind, QStringLiteral("instrumental"));
        // /api/search: the synced lyrics of the version that has the same length.
        const QByteArray search = "[{\"duration\": 320, \"syncedLyrics\": \"[00:01.00]live\"}, "
                                  "{\"duration\": 201, \"plainLyrics\": \"plain\"}, "
                                  "{\"duration\": 199, \"syncedLyrics\": \"[00:01.00]studio\"}]";
        QCOMPARE(Lyrics::pickFromApi(search, 200000, &kind), QStringLiteral("[00:01.00]studio"));
        QCOMPARE(Lyrics::pickFromApi("[{\"duration\": 320, \"syncedLyrics\": \"[00:01.00]live\"}]", 200000, &kind), QString());
        QVERIFY(kind.isEmpty());
        QCOMPARE(Lyrics::pickFromApi("not json", 1000, &kind), QString());
        QVERIFY(kind.isEmpty());
        // Song keys ignore case and spaces around, and the length to the second.
        QCOMPARE(Lyrics::cacheKey(" Song ", "ARTIST", "Album", 200400), Lyrics::cacheKey("song", "artist", "album", 199800));
        QVERIFY(Lyrics::cacheKey("song", "artist", "album", 200000) != Lyrics::cacheKey("song", "artist", "album", 230000));
    }

    void lyricsComeFromTheCacheAndStayOffline()
    {
        Lyrics lyrics(nullptr);
        QCOMPARE(lyrics.online(), false); // off by default
        QCOMPARE(lyrics.status(), QStringLiteral("off"));
        // Off: nothing is looked up, not even in the cache.
        lyrics.lookUp("Song", "Artist", "Album", 200000);
        QCOMPARE(lyrics.status(), QStringLiteral("off"));

        // Nowhere to ask (a closed port): a lookup ends in "error" and isn't cached.
        lyrics.setApiBase(QStringLiteral("http://127.0.0.1:9"));
        lyrics.setOnline(true);
        QSignalSpy status(&lyrics, &Lyrics::statusChanged);
        lyrics.lookUp("Nowhere", "Nobody", "", 100000);
        QCOMPARE(lyrics.status(), QStringLiteral("loading"));
        QTRY_COMPARE_WITH_TIMEOUT(lyrics.status(), QStringLiteral("error"), 10000);
        QVERIFY(!lyrics.found());
        QVERIFY(QDir(lyrics.cacheFolder()).entryList(QDir::Files).isEmpty());

        // In the cache: synced lyrics follow the position.
        QDir().mkpath(lyrics.cacheFolder());
        QFile f(lyrics.cacheFolder() + "/" + Lyrics::cacheKey("Song", "Artist", "Album", 200000) + ".lrc");
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("[00:02.00]one\n[00:04.00]two\n[00:06.00]three\n");
        f.close();
        lyrics.lookUp("Song", "Artist", "Album", 200000);
        QCOMPARE(lyrics.status(), QStringLiteral("synced"));
        QCOMPARE(lyrics.lines(), (QStringList{"one", "two", "three"}));
        QVERIFY(lyrics.found());
        QCOMPARE(lyrics.currentIndex(), -1);
        QSignalSpy line(&lyrics, &Lyrics::lineChanged);
        lyrics.updatePosition(4100);
        QCOMPARE(lyrics.currentIndex(), 1);
        QCOMPARE(lyrics.previousLine(), QStringLiteral("one"));
        QCOMPARE(lyrics.currentLine(), QStringLiteral("two"));
        QCOMPARE(lyrics.nextLine(), QStringLiteral("three"));
        QCOMPARE(lyrics.lineStart(), 4000);
        QCOMPARE(lyrics.lineEnd(), 6000);
        lyrics.updatePosition(4500); // same line: no signal
        QCOMPARE(line.count(), 1);
        lyrics.updatePosition(1850); // seeking back (lines show up a moment early)
        QCOMPARE(lyrics.currentIndex(), 0);
        lyrics.updatePosition(0);
        QCOMPARE(lyrics.currentIndex(), -1);

        // Known to have none: remembered, no network.
        QFile none(lyrics.cacheFolder() + "/" + Lyrics::cacheKey("Quiet", "Band", "", 90000) + ".none");
        QVERIFY(none.open(QIODevice::WriteOnly));
        none.close();
        lyrics.lookUp("Quiet", "Band", "", 90000);
        QCOMPARE(lyrics.status(), QStringLiteral("notfound"));
        QVERIFY(lyrics.lines().isEmpty());
        QVERIFY(!lyrics.found());

        // The clock was corrected after the miss. Don't wait for it to catch up.
        QVERIFY(none.open(QIODevice::Append));
        QVERIFY(none.setFileTime(QDateTime::currentDateTimeUtc().addDays(30), QFileDevice::FileModificationTime));
        none.close();
        lyrics.lookUp("Song", "Artist", "Album", 200000);
        lyrics.lookUp("Quiet", "Band", "", 90000);
        QCOMPARE(lyrics.status(), QStringLiteral("loading"));

        // Whether a song has words is only said once its search ends: until then it stays as the
        // last song left it. An instrumental has none.
        lyrics.lookUp("Song", "Artist", "Album", 200000);
        QVERIFY(lyrics.found());
        QSignalSpy found(&lyrics, &Lyrics::foundChanged);
        lyrics.lookUp("Nowhere else", "Nobody", "", 100000);
        QCOMPARE(lyrics.status(), QStringLiteral("loading"));
        QVERIFY(lyrics.found());
        QCOMPARE(found.count(), 0);
        QTRY_COMPARE_WITH_TIMEOUT(lyrics.status(), QStringLiteral("error"), 10000);
        QVERIFY(!lyrics.found());
        QCOMPARE(found.count(), 1);
        QFile quiet(lyrics.cacheFolder() + "/" + Lyrics::cacheKey("Etude", "Pianist", "", 90000) + ".instrumental");
        QVERIFY(quiet.open(QIODevice::WriteOnly));
        quiet.close();
        lyrics.lookUp("Etude", "Pianist", "", 90000);
        QCOMPARE(lyrics.status(), QStringLiteral("instrumental"));
        QVERIFY(!lyrics.found());

        // Nothing playing.
        // The timing correction of a song is remembered for that song only.
        lyrics.lookUp("Song", "Artist", "Album", 200000);
        QCOMPARE(lyrics.songOffset(), 0);
        lyrics.adjustSongOffset(250);
        lyrics.adjustSongOffset(250);
        QCOMPARE(lyrics.songOffset(), 500);
        lyrics.setGlobalOffset(-100);
        QCOMPARE(lyrics.offset(), 400);
        lyrics.updatePosition(4100); // the lines come 0.4 s later: still the first one
        QCOMPARE(lyrics.currentIndex(), 0);
        QCOMPARE(QSettings().value("lyrics/offsets/" + Lyrics::cacheKey("Song", "Artist", "Album", 200000)).toInt(), 500);
        lyrics.lookUp("Quiet", "Band", "", 90000);
        QCOMPARE(lyrics.songOffset(), 0);
        lyrics.lookUp("Song", "Artist", "Album", 200000);
        QCOMPARE(lyrics.songOffset(), 500);
        lyrics.resetSongOffset();
        lyrics.setGlobalOffset(0);
        QVERIFY(!QSettings().contains("lyrics/offsets/" + Lyrics::cacheKey("Song", "Artist", "Album", 200000)));
        QVERIFY(lyrics.timeline().size() >= 3);

        lyrics.lookUp("", "", "", 0);
        QCOMPARE(lyrics.status(), QStringLiteral("idle"));
        lyrics.setOnline(false);
        QCOMPARE(lyrics.status(), QStringLiteral("off"));
        QVERIFY(!QSettings().value("lyrics/online").toBool());
    }

    // ---------------------------------------------------------------- streaming files
    void brokenLyricsReplyIsNotCached()
    {
        QTemporaryDir tmp;
        QVERIFY(QDir().mkpath(tmp.filePath("api")));
        QFile bad(tmp.filePath("api/search"));
        QVERIFY(bad.open(QIODevice::WriteOnly));
        bad.write("[{");
        bad.close();
        Lyrics lyrics(nullptr);
        lyrics.setApiBase(QUrl::fromLocalFile(tmp.path()).toString());
        lyrics.setOnline(true);
        lyrics.lookUp("Broken", "Artist", {}, 0);
        QTRY_COMPARE(lyrics.status(), QStringLiteral("error"));
        QVERIFY(!QFile::exists(lyrics.cacheFolder() + "/" + Lyrics::cacheKey("Broken", "Artist", {}, 0) + ".none"));
        lyrics.setOnline(false);
    }

    void lyricsCacheLeavesOtherFilesAlone()
    {
        const QString cache = Lyrics(nullptr).cacheFolder();
        QVERIFY(QDir().mkpath(cache));
        const QString ours = Lyrics::cacheKey("Old", "Band", {}, 0) + ".lrc";
        const QString other = "notes.txt";
        for (const auto &name : {ours, other}) {
            QFile f(cache + "/" + name);
            QVERIFY(f.open(QIODevice::WriteOnly));
            QVERIFY(f.setFileTime(QDateTime::currentDateTime().addDays(-200), QFileDevice::FileModificationTime));
        }
        Lyrics lyrics(nullptr);
        QVERIFY(!QFile::exists(cache + "/" + ours));
        QVERIFY(QFile::exists(cache + "/" + other));
    }

    void streamingFilesAreWritten()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        StreamShare::Song song;
        song.title = QStringLiteral("Neon  Rain ");
        song.artist = QStringLiteral("Midnight Arcade");
        song.album = QStringLiteral("City Lights");
        song.artUrl = QStringLiteral("file:///tmp/art.png");
        song.positionMs = 61500;
        song.lengthMs = 184000;
        song.playing = true;
        QCOMPARE(StreamShare::textFor(song), QStringLiteral("Midnight Arcade — Neon Rain"));
        const QString folder = dir.path() + "/deep/folder";
        QVERIFY(StreamShare::write(folder, song));
        QFile txt(folder + "/now-playing.txt");
        QVERIFY(txt.open(QIODevice::ReadOnly));
        QCOMPARE(QString::fromUtf8(txt.readAll()), QStringLiteral("Midnight Arcade — Neon Rain"));
        QFile js(folder + "/now-playing.json");
        QVERIFY(js.open(QIODevice::ReadOnly));
        const QJsonObject o = QJsonDocument::fromJson(js.readAll()).object();
        QCOMPARE(o.value("title").toString(), QStringLiteral("Neon  Rain "));
        QCOMPARE(o.value("artist").toString(), QStringLiteral("Midnight Arcade"));
        QCOMPARE(o.value("album").toString(), QStringLiteral("City Lights"));
        QCOMPARE(o.value("artUrl").toString(), QStringLiteral("file:///tmp/art.png"));
        QCOMPARE(o.value("position").toDouble(), 61.5);
        QCOMPARE(o.value("length").toDouble(), 184.0);
        QCOMPARE(o.value("playing").toBool(), true);
        QVERIFY(!o.value("updated").toString().isEmpty());
        // No artist: just the title. Nothing playing: an empty text (OBS shows nothing).
        song.artist.clear();
        QCOMPARE(StreamShare::textFor(song), QStringLiteral("Neon Rain"));
        txt.close(); // (Windows replaces no file that is open)
        js.close();
        QVERIFY(StreamShare::write(folder, StreamShare::Song{}));
        QVERIFY(txt.open(QIODevice::ReadOnly));
        QVERIFY(txt.readAll().isEmpty());
        txt.close();
        // Nowhere to write.
        QFile blocker(dir.path() + "/file");
        QVERIFY(blocker.open(QIODevice::WriteOnly));
        blocker.close();
        QVERIFY(!StreamShare::write(dir.path() + "/file/sub", song));

        // The setting: off by default, the folder in the app's data folder.
        StreamShare share(nullptr);
        share.activate();
        QVERIFY(!share.enabled());
        QCOMPARE(share.folder(), StreamShare::defaultFolder());
        share.setFolder(folder);
        QCOMPARE(share.folder(), QDir::cleanPath(folder));
        share.setFolder({});
        QCOMPARE(share.folder(), StreamShare::defaultFolder());

        // A write that fails (a file in use) is tried again a moment later.
        share.setFolder(dir.path() + "/file/later");
        share.setEnabled(true);
        QVERIFY(QFile::remove(dir.path() + "/file"));
        QTRY_VERIFY(QFile::exists(dir.path() + "/file/later/now-playing.json"));
        share.setEnabled(false);

        // Turned off, and when the app quits: the files say nothing is playing (an overlay
        // doesn't show the last song forever).
        auto cleared = [&folder] {
            QFile t(folder + "/now-playing.txt"), j(folder + "/now-playing.json");
            if (!t.open(QIODevice::ReadOnly) || !j.open(QIODevice::ReadOnly))
                return false;
            const QJsonObject o = QJsonDocument::fromJson(j.readAll()).object();
            return t.readAll().isEmpty() && o.value("playing") == QJsonValue(false) && o.value("title").toString().isEmpty();
        };
        song.artist = QStringLiteral("Midnight Arcade");
        share.setFolder(folder);
        QVERIFY(StreamShare::write(folder, song)); // left after a crash, nothing playing now
        share.setEnabled(true);
        QVERIFY(cleared());
        QVERIFY(StreamShare::write(folder, song)); // (a song arrived)
        QVERIFY(!cleared());
        share.setEnabled(false);
        QVERIFY(cleared());
        share.setEnabled(true);
        QVERIFY(StreamShare::write(folder, song));
        QMetaObject::invokeMethod(QCoreApplication::instance(), "aboutToQuit");
        QVERIFY(cleared());
        {
            StreamShare other(nullptr); // (on, from the setting)
            other.activate();
            QVERIFY(other.enabled());
            QVERIFY(StreamShare::write(folder, song));
        }
        QVERIFY(cleared());
        // A second launch exits before activate(), with streaming on in the settings.
        {
            StreamShare other(nullptr);
            QVERIFY(other.enabled());
            QVERIFY(StreamShare::write(folder, song));
            QTest::qWait(500);
        }
        QVERIFY(!cleared());
        share.setEnabled(false);
    }

    // ---------------------------------------------------------------- auto-switch
    void autoSwitchRulesMatch()
    {
        QVERIFY(AutoSwitch::inWindow(QTime(22, 0), QTime(7, 0), QTime(23, 30)));
        QVERIFY(AutoSwitch::inWindow(QTime(22, 0), QTime(7, 0), QTime(3, 0)));
        QVERIFY(AutoSwitch::inWindow(QTime(22, 0), QTime(7, 0), QTime(22, 0)));
        QVERIFY(!AutoSwitch::inWindow(QTime(22, 0), QTime(7, 0), QTime(7, 0)));
        QVERIFY(!AutoSwitch::inWindow(QTime(22, 0), QTime(7, 0), QTime(12, 0)));
        QVERIFY(AutoSwitch::inWindow(QTime(13, 0), QTime(14, 0), QTime(13, 59)));
        QVERIFY(!AutoSwitch::inWindow(QTime(13, 0), QTime(13, 0), QTime(13, 0)));

        const QVariantList rules{QVariantMap{{"app", "spotify"}, {"skin", "builtin:vu"}},
                                 QVariantMap{{"app", "vlc"}, {"skin", ""}}};
        QVariantMap night{{"on", true}, {"from", "22:00"}, {"to", "07:00"}, {"skin", "builtin:dusk"}};
        QCOMPARE(AutoSwitch::pick(rules, night, "spotify", QTime(12, 0)), QStringLiteral("builtin:vu"));
        QCOMPARE(AutoSwitch::pick(rules, night, "spotify", QTime(23, 0)), QStringLiteral("builtin:vu")); // the app is more specific
        QCOMPARE(AutoSwitch::pick(rules, night, "firefox", QTime(23, 0)), QStringLiteral("builtin:dusk"));
        QCOMPARE(AutoSwitch::pick(rules, night, "vlc", QTime(23, 0)), QStringLiteral("builtin:dusk"));
        QCOMPARE(AutoSwitch::pick(rules, night, "firefox", QTime(12, 0)), QString());
        night["on"] = false;
        QCOMPARE(AutoSwitch::pick(rules, night, "firefox", QTime(23, 0)), QString());
    }

    void oldRulesSurviveToggling()
    {
        QSettings s;
        const QByteArray rules = R"([{"app":"spotify","skin":"builtin:neon-hud"}])";
        const QByteArray night = R"({"from":"22:00","on":true,"skin":"builtin:midnight","to":"07:00"})";
        s.setValue("autoswitch/rules", rules);
        s.setValue("autoswitch/night", night);
        AutoSwitch sw(nullptr);
        QCOMPARE(sw.rules().first().toMap().value("skin").toString(), QStringLiteral("builtin:vu"));
        QCOMPARE(sw.night().value("skin").toString(), QStringLiteral("builtin:dusk"));
        sw.setEnabled(true);
        sw.setEnabled(false);
        const auto savedRules = s.value("autoswitch/rules").toByteArray();
        const auto savedNight = s.value("autoswitch/night").toByteArray();
        s.remove("autoswitch/rules");
        s.remove("autoswitch/night");
        QCOMPARE(savedRules, rules);
        QCOMPARE(savedNight, night);
    }

    void autoSwitchLeavesManualChoicesAlone()
    {
        SkinManager skins(nullptr);
        skins.setActiveSkinId("builtin:card");
        AutoSwitch sw(nullptr);
        sw.setRule("spotify", "builtin:vu");
        sw.setNight(true, "22:00", "7:00", "builtin:dusk");
        QCOMPARE(sw.night().value("to").toString(), QStringLiteral("07:00"));
        QCOMPARE(sw.rules().size(), 1);

        sw.evaluate("spotify", QTime(12, 0)); // off: nothing happens
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:card"));
        sw.setEnabled(true);
        sw.evaluate("spotify", QTime(12, 0));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:vu"));
        // Picked by hand: it stays while nothing changes…
        skins.setActiveSkinId("builtin:bar");
        sw.evaluate("spotify", QTime(12, 1));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:bar"));
        // …another app with no rule brings back the player you picked…
        sw.evaluate("firefox", QTime(12, 2));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:bar"));
        // …the night comes…
        sw.evaluate("firefox", QTime(22, 30));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:dusk"));
        // …music stopping changes nothing, and the morning brings your player back.
        sw.evaluate("", QTime(23, 0));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:dusk"));
        sw.evaluate("firefox", QTime(8, 0));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:bar"));
        // A rule for a player that is gone is skipped.
        sw.setRule("vlc", "no-such-player");
        sw.evaluate("vlc", QTime(12, 0));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:bar"));
        sw.setRule("spotify", "");
        sw.setRule("vlc", "");
        QVERIFY(sw.rules().isEmpty());
        // The clock is only watched for an active night rule.
        QVERIFY(sw.watchesClock());
        sw.setNight(false, "22:00", "07:00", "builtin:dusk");
        QVERIFY(!sw.watchesClock());
        sw.setNight(true, "22:00", "07:00", "builtin:dusk");
        QVERIFY(sw.watchesClock());
        sw.setEnabled(false);
        QVERIFY(!sw.watchesClock());

        // Pictures (--snapshot, --render) never switch players, nor remember one as picked by hand.
        sw.setEnabled(true);
        sw.setRule("spotify", "builtin:vu");
        sw.setPassive();
        QVERIFY(!sw.watchesClock());
        sw.evaluate("spotify", QTime(12, 0));
        QCOMPARE(skins.activeSkinId(), QStringLiteral("builtin:bar"));
        skins.setActiveSkinId("builtin:card");
        QCOMPARE(QSettings().value("autoswitch/manual").toString(), QStringLiteral("builtin:bar"));
        skins.setActiveSkinId("builtin:bar");
        sw.setRule("spotify", "");
        sw.setNight(false, "22:00", "07:00", "");
        sw.setEnabled(false);
    }

    // ---------------------------------------------------------------- update check
    void versionsCompare()
    {
        QCOMPARE(UpdateChecker::compareVersions("1.2.0", "1.2.0"), 0);
        QCOMPARE(UpdateChecker::compareVersions("v1.2.0", "1.2"), 0);
        QCOMPARE(UpdateChecker::compareVersions("1.10.0", "1.9.9"), 1);
        QCOMPARE(UpdateChecker::compareVersions("1.2.1", "1.2.10"), -1);
        QCOMPARE(UpdateChecker::compareVersions("2.0.0", "1.99.99"), 1);
        QCOMPARE(UpdateChecker::compareVersions("1.3.0-beta.1", "1.3.0"), -1);
        QCOMPARE(UpdateChecker::compareVersions("1.3.0-beta.2", "1.3.0-beta.10"), -1);
        QCOMPARE(UpdateChecker::compareVersions("1.3.0-alpha", "1.3.0-beta"), -1);
        QCOMPARE(UpdateChecker::compareVersions("1.3.0-rc.1", "1.2.9"), 1);
        QCOMPARE(UpdateChecker::compareVersions("1.2.0", "garbage"), 1);
        QCOMPARE(UpdateChecker::compareVersions("", "1.0"), -1);

        auto [v, url] = UpdateChecker::parseRelease("{\"tag_name\": \"v1.3.0\", \"html_url\": \"https://github.com/o/r/releases/tag/v1.3.0\"}");
        QCOMPARE(v, QStringLiteral("1.3.0"));
        QCOMPARE(url, QStringLiteral("https://github.com/o/r/releases/tag/v1.3.0"));
        QVERIFY(UpdateChecker::parseRelease("{\"tag_name\": \"v1.4.0\", \"prerelease\": true}").first.isEmpty());
        QVERIFY(UpdateChecker::parseRelease("{\"tag_name\": \"<script>\"}").first.isEmpty());
        QVERIFY(UpdateChecker::parseRelease("[]").first.isEmpty());
    }

    // ---------------------------------------------------------------- template packs
    void inflateMatchesZlib()
    {
        QByteArray text;
        for (int i = 0; i < 3000; ++i)
            text += QByteArray::number(i * 7919 % 1000) + (i % 3 ? " cat " : " meow\n");
        QByteArray noise(70000, Qt::Uninitialized);
        quint32 x = 12345;
        for (auto &c : noise) { // incompressible: stored blocks
            x = x * 1103515245u + 12345u;
            c = char(x >> 24);
        }
        for (const QByteArray &data : {text, noise, QByteArray("a"), QByteArray(100000, 'z')}) {
            const QByteArray z = qCompress(data, 9);
            bool ok = false;
            QCOMPARE(NecoPack::inflate(z.mid(6, z.size() - 10), data.size() + 10, &ok), data);
            QVERIFY2(ok, qPrintable(QStringLiteral("%1 bytes, %2 compressed").arg(data.size()).arg(z.size())));
        }
        bool empty = false; // a lone fixed block holding just its end code
        QVERIFY(NecoPack::inflate(QByteArray("\x03\x00", 2), 10, &empty).isEmpty());
        QVERIFY(empty);
        // A zip bomb stops at the limit; garbage fails.
        const QByteArray zeros = qCompress(QByteArray(1 << 20, '\0'), 9);
        bool ok = true;
        QVERIFY(NecoPack::inflate(zeros.mid(6, zeros.size() - 10), 1000, &ok).isEmpty());
        QVERIFY(!ok);
        NecoPack::inflate(QByteArray("\xff\xff\xff\xff\xff", 5), 1000, &ok);
        QVERIFY(!ok);
        QCOMPARE(NecoPack::crc32("123456789"), 0xCBF43926u);
    }

    void packsImport()
    {
        SkinManager m(nullptr);
        QTemporaryDir dir;
        const QByteArray a = QJsonDocument(player("Pack One")).toJson(), b = QJsonDocument(player("Pack Two")).toJson();
        auto writePack = [&dir](const QString &name, const QByteArray &zip) {
            QFile f(dir.path() + "/" + name);
            if (!f.open(QIODevice::WriteOnly))
                return QUrl();
            f.write(zip);
            f.close();
            return QUrl::fromLocalFile(f.fileName());
        };
        const int before = m.listSkins().size();
        QSignalSpy changed(&m, &SkinManager::skinsChanged), starred(&m, &SkinManager::favoritesChanged);
        // (zipped by the macOS Finder: "__MACOSX/" and "._" files hold Finder data, not players)
        const QByteArray appleDouble("\x00\x05\x16\x07\x00\x02\x00\x00Mac OS X", 16);
        const auto r = m.importSkin(writePack("cozy.necopack", makeZip({{"players/one.neco", a}, {"two.neco", b, false},
                                                                         {"LICENSE.txt", "CC BY 4.0"}, {"players/", {}},
                                                                         {"__MACOSX/players/._one.neco", appleDouble},
                                                                         {"players/._two.neco", appleDouble}})));
        QVERIFY2(r.value("ok").toBool(), qPrintable(r.value("error").toString()));
        QCOMPARE(r.value("count").toInt(), 2);
        // One change for the whole pack (one gallery rebuild), both players starred at once.
        QCOMPARE(changed.count(), 1);
        QCOMPARE(starred.count(), 1);
        QVERIFY(m.favorites().contains(r.value("id").toString()));
        QCOMPARE(r.value("pack").toString(), QStringLiteral("cozy"));
        QCOMPARE(r.value("name").toString(), QStringLiteral("Pack One"));
        QCOMPARE(m.listSkins().size(), before + 2);
        QVERIFY(m.exists(r.value("id").toString()));

        // Both pass validation. Pretty-printing the second pushes it past the on-disk
        // limit, so writing fails after the first file has already been created.
        auto large = player("Too large");
        QJsonArray padding;
        for (int i = 0; i < 85000; ++i)
            padding.append(0);
        for (int i = 0; i < 125; ++i) {
            QJsonArray around; // (QJsonArray{padding} is a copy of it for some compilers)
            around.append(padding);
            padding = around;
        }
        large["padding"] = padding;
        QVERIFY(SkinManager::validate(large).isEmpty());
        const auto files = QDir(m.skinsFolder()).entryList(QDir::Files);
        const auto stars = m.favorites();
        const auto failed = m.importSkin(writePack("partial.necopack", makeZip({
            {"one.neco", a}, {"big.neco", QJsonDocument(large).toJson(QJsonDocument::Compact)}})));
        QVERIFY(!failed.value("ok").toBool());
        QVERIFY(m.saveError().contains("MiB"));
        QCOMPARE(QDir(m.skinsFolder()).entryList(QDir::Files), files);
        QCOMPARE(m.favorites(), stars);
        QCOMPARE(changed.count(), 1);
        QCOMPARE(starred.count(), 1);

        // Unsafe names, a broken player or garbage: nothing gets in.
        for (const char *evil : {"../evil.neco", "/etc/evil.neco", "C:\\evil.neco", "ok/../../evil.neco"}) {
            const auto bad = m.importSkin(writePack("evil.necopack", makeZip({{"fine.neco", a}, {evil, b}})));
            QVERIFY2(!bad.value("ok").toBool(), qPrintable(evil));
        }
        QVERIFY(!m.importSkin(writePack("broken.necopack", makeZip({{"fine.neco", a}, {"bad.neco", "{not json"}}))).value("ok").toBool());
        QVERIFY(!m.importSkin(writePack("empty.necopack", makeZip({{"README.md", "hello"}}))).value("ok").toBool());
        QVERIFY(!m.importSkin(writePack("junk.necopack", "PK\x03\x04 but not really a zip")).value("ok").toBool());
        QByteArray damaged = makeZip({{"one.neco", a}});
        damaged[40] = char(damaged[40] ^ 0x55);
        QVERIFY(!m.importSkin(writePack("damaged.necopack", damaged)).value("ok").toBool());
        QCOMPARE(m.listSkins().size(), before + 2);

        // Limits: too many files, or too much once unpacked.
        QList<ZipFile> many;
        for (int i = 0; i < 201; ++i)
            many.append({QStringLiteral("f%1.txt").arg(i), "x"});
        QString error;
        QVERIFY(NecoPack::read(makeZip(many), &error).isEmpty());
        QVERIFY(!error.isEmpty());
        NecoPack::Limits small;
        small.maxTotalBytes = 1000;
        error.clear();
        QVERIFY(NecoPack::read(makeZip({{"a.neco", QByteArray(600, 'a')}, {"b.neco", QByteArray(600, 'b')}}), &error, small).isEmpty());
        QVERIFY(!error.isEmpty());

        // A plain .neco still imports as before.
        QFile single(dir.path() + "/single.neco");
        QVERIFY(single.open(QIODevice::WriteOnly));
        single.write(QJsonDocument(player("Single")).toJson());
        single.close();
        QVERIFY(m.importSkin(QUrl::fromLocalFile(single.fileName())).value("ok").toBool());
    }

    void deletingInTestsNeverUsesTheRealTrash()
    {
        SkinManager m(nullptr);
        const QString id = m.saveSkin(QString::fromUtf8(QJsonDocument(player("Bye")).toJson()));
        QVERIFY(!id.isEmpty());
        const auto r = m.removeSkin(id);
        QVERIFY(!r.value("ok").toBool());
        QVERIFY(m.exists(id));
        QVERIFY(m.isFavorite(id));
        QVERIFY(m.deleteSkin(id));
        QVERIFY(!m.removeSkin("builtin:card").value("ok").toBool());
    }

    void windowTintIsSanitized()
    {
        QJsonObject skin = player("Tinted");
        skin["window"] = QJsonObject{{"albumTint", true}, {"albumTintAmount", 7}};
        QVERIFY(SkinManager::validate(skin).isEmpty());
        QCOMPARE(skin["window"].toObject().value("albumTint").toBool(), true);
        QCOMPARE(skin["window"].toObject().value("albumTintAmount").toDouble(), 1.0);
        skin["window"] = QJsonObject{{"albumTint", "yes"}};
        QVERIFY(SkinManager::validate(skin).isEmpty());
        QVERIFY(!skin.contains("window"));
    }

    // The socket other launches talk to, and the lock next to it, are in a folder only this user
    // can open: the runtime folder, or (too deep for a socket) a private one in the temporary one.
    void instanceSocketIsPrivate()
    {
#ifdef Q_OS_WIN
        QSKIP("named pipes are per user on Windows");
#else
        const QByteArray oldRuntime = qgetenv("XDG_RUNTIME_DIR"), oldTmp = qgetenv("TMPDIR");
        const bool hadRuntime = qEnvironmentVariableIsSet("XDG_RUNTIME_DIR"), hadTmp = qEnvironmentVariableIsSet("TMPDIR");
        const auto restore = qScopeGuard([&] {
            hadRuntime ? qputenv("XDG_RUNTIME_DIR", oldRuntime) : qunsetenv("XDG_RUNTIME_DIR");
            hadTmp ? qputenv("TMPDIR", oldTmp) : qunsetenv("TMPDIR");
        });
        const auto ownerOnly = QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner;
        const auto others = QFile::ReadGroup | QFile::WriteGroup | QFile::ExeGroup | QFile::ReadOther | QFile::WriteOther | QFile::ExeOther;
        QTemporaryDir runtime(QStringLiteral("/tmp/neco-rt-XXXXXX")), tmp(QStringLiteral("/tmp/neco-tmp-XXXXXX"));
        QVERIFY(runtime.isValid() && tmp.isValid());
        QVERIFY(QFile::setPermissions(runtime.path(), ownerOnly));
        const QString uid = QString::number(::getuid());

        qputenv("XDG_RUNTIME_DIR", QFile::encodeName(runtime.path()));
        qputenv("TMPDIR", QFile::encodeName(tmp.path()));
        QCOMPARE(SingleInstance::socketName(), runtime.path() + "/necos-miniplayer-" + uid + ".socket");
        QCOMPARE(SingleInstance::lockPath(), runtime.path() + "/necos-miniplayer-" + uid + ".lock");

        // A runtime folder too deep for a socket: not the shared temporary folder itself.
        const QString deep = runtime.path() + "/" + QString(60, 'a') + "/" + QString(60, 'b');
        QVERIFY(QDir().mkpath(deep));
        QVERIFY(QFile::setPermissions(deep, ownerOnly));
        qputenv("XDG_RUNTIME_DIR", QFile::encodeName(deep));
        const QString own = tmp.path() + "/necos-miniplayer-" + uid;
        QCOMPARE(SingleInstance::socketName(), own + "/necos-miniplayer-" + uid + ".socket");
        QCOMPARE(SingleInstance::lockPath(), own + "/necos-miniplayer-" + uid + ".lock");
        QVERIFY(!(QFileInfo(own).permissions() & others));
        // Opened up behind our back: made private again before it is used.
        QVERIFY(QFile::setPermissions(own, ownerOnly | QFile::ReadOther | QFile::ExeOther | QFile::ReadGroup | QFile::ExeGroup));
        QCOMPARE(SingleInstance::socketName(), own + "/necos-miniplayer-" + uid + ".socket");
        QVERIFY(!(QFileInfo(own).permissions() & others));
#endif
    }
};

QTEST_GUILESS_MAIN(TstFeatures)
#include "tst_features.moc"
