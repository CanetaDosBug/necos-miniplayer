// Tests media control against FAKE MPRIS players on D-Bus: the same protocol that
// Spotify, Firefox, Chrome/Brave (YouTube, YT Music…) and VLC speak.
#include "autoswitch.h"
#include "mediacontroller.h"
#include "localization.h"
#include "lyrics.h"
#include "skinmanager.h"
#include "appvolume.h"
#include <QProcess>
#include <QScopeGuard>
#include "sourcefilter.h"

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QDBusVirtualObject>
#include <QImage>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QStandardPaths>
#include <QTcpServer>
#include <QTcpSocket>
#include <QtTest>

class FakeMpris;

class FakeRoot : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(QString Identity READ identity)
    Q_PROPERTY(bool CanRaise READ canRaise)
public:
    explicit FakeRoot(QObject *parent, QString name) : QDBusAbstractAdaptor(parent), m_name(std::move(name)) {}
    QString identity() const { return m_name; }
    bool canRaise() const { return true; }
    int raised = 0;
public slots:
    void Raise() { ++raised; }
private:
    QString m_name;
};

class FakePlayer : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ status)
    Q_PROPERTY(QVariantMap Metadata READ metadata)
    Q_PROPERTY(qlonglong Position READ position)
    Q_PROPERTY(double Rate READ rate)
    Q_PROPERTY(bool Shuffle READ shuffle WRITE setShuffle)
    Q_PROPERTY(QString LoopStatus READ loopStatus WRITE setLoopStatus)
    Q_PROPERTY(double Volume READ volume WRITE setVolume)
    Q_PROPERTY(bool CanSeek READ canSeek)
public:
    explicit FakePlayer(QObject *parent) : QDBusAbstractAdaptor(parent) {}
    QString status() const { return m_status; }
    QVariantMap metadata() const { return m_meta; }
    qlonglong position() const { return m_position; }
    double rate() const { return 1.0; }
    bool shuffle() const { return m_shuffle; }
    void setShuffle(bool s) { m_shuffle = s; }
    QString loopStatus() const { return m_loop; }
    void setLoopStatus(const QString &l) { m_loop = l; }
    double volume() const { return m_volume; }
    void setVolume(double v) { m_volume = v; }
    bool canSeek() const { return true; }

    QString m_status = QStringLiteral("Playing");
    QVariantMap m_meta;
    qlonglong m_position = 30'000'000;
    bool m_shuffle = false;
    QString m_loop = QStringLiteral("None");
    double m_volume = 0.8;
    int playPauseCalls = 0, nextCalls = 0, previousCalls = 0;
    QString lastSetTrack;
    qlonglong lastSetPosition = -1, lastSeekOffset = 0;

public slots:
    void PlayPause() { ++playPauseCalls; }
    void Next() { ++nextCalls; }
    void Previous() { ++previousCalls; }
    void SetPosition(const QDBusObjectPath &track, qlonglong pos) { lastSetTrack = track.path(); lastSetPosition = pos; }
    void Seek(qlonglong offset) { lastSeekOffset = offset; }
};

// A complete "player", on its own bus connection (like a real app).
class FakeMpris : public QObject
{
    Q_OBJECT
public:
    FakeMpris(const QString &suffix, const QString &identity)
        : conn(QDBusConnection::connectToBus(QDBusConnection::SessionBus, "fake-" + QString(suffix).replace('.', '_')))
        , service("org.mpris.MediaPlayer2." + suffix)
    {
        root = new FakeRoot(this, identity);
        player = new FakePlayer(this);
        player->m_meta = {
            {"mpris:trackid", QVariant::fromValue(QDBusObjectPath("/org/necos/track/" + suffix))},
            {"xesam:title", "Song by " + identity},
            {"xesam:artist", QStringList{"Artista A", "Artista B"}},
            {"xesam:album", "Album"},
            {"mpris:length", qlonglong(200'000'000)},
            {"mpris:artUrl", "https://open.spotify.com/image/abc123"},
        };
        conn.registerObject("/org/mpris/MediaPlayer2", this);
        conn.registerService(service);
    }
    ~FakeMpris() override
    {
        conn.unregisterService(service);
        QDBusConnection::disconnectFromBus(conn.name());
    }
    void changed(const QVariantMap &props)
    {
        auto sig = QDBusMessage::createSignal("/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged");
        sig << QStringLiteral("org.mpris.MediaPlayer2.Player") << props << QStringList();
        conn.send(sig);
    }
    void setStatus(const QString &s)
    {
        player->m_status = s;
        changed({{"PlaybackStatus", s}});
    }

    QDBusConnection conn;
    QString service;
    FakeRoot *root;
    FakePlayer *player;
};

// A backend driven by the test itself (no D-Bus): what a player reports, exactly when.
class ScriptedBackend : public MediaBackend
{
    Q_OBJECT
public:
    using MediaBackend::MediaBackend;
    void playPause(const QString &) override {}
    void next(const QString &) override {}
    void previous(const QString &) override {}
    void seek(const QString &, qint64, qint64, const QString &) override {}
    void setShuffle(const QString &, bool) override {}
    void setLoop(const QString &, const QString &) override {}
    void setVolume(const QString &, double) override {}
    void raise(const QString &) override {}
    void refreshPosition(const QString &) override {}
};

class TstMedia : public QObject
{
    Q_OBJECT
private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test"));
        if (!QDBusConnection::sessionBus().isConnected())
            QSKIP("no D-Bus session bus");
    }

    // A gallery card at rest holds the moment it shows (following the song would draw it again four
    // times a second), and takes the new one when the song changes or when it wakes up.
    void aRestingCardHoldsItsMoment()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        const bool filtered = mc.filterSources();
        mc.setFilterSources(false);
        Localization lang(nullptr);
        SkinManager skins(nullptr);
        Lyrics lyrics(nullptr);
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
        QQmlComponent comp(&engine);
        comp.setData("import Necos\nNowPlaying { running: false }", QUrl());
        std::unique_ptr<QObject> card(comp.createWithInitialProperties({{"frozen", true}}));
        QVERIFY2(card, qPrintable(comp.errorString()));
        const auto shows = [&] { return card->property("position").toLongLong(); };

        TrackInfo song;
        song.title = QStringLiteral("One");
        song.artist = QStringLiteral("Somebody");
        song.lengthMs = 200000;
        emit backend->playerAdded("p", "Player");
        emit backend->trackChanged("p", song);
        emit backend->statusChanged("p", "Paused");
        emit backend->positionChanged("p", 30000);
        const qint64 held = shows();
        emit backend->positionChanged("p", 90000);
        QCOMPARE(mc.position(), 90000);
        QCOMPARE(shows(), held);
        song.title = QStringLiteral("Two");
        emit backend->trackChanged("p", song);
        QCOMPARE(shows(), mc.position());
        emit backend->positionChanged("p", 120000);
        card->setProperty("frozen", false);
        QCOMPARE(shows(), mc.position());
        emit backend->positionChanged("p", 150000);
        QCOMPARE(shows(), mc.position()); // awake, it follows
        mc.setFilterSources(filtered);
    }

    // While the volume is on screen it is read when the system says it changed, not by starting a
    // program every two seconds. If nobody can say so (any more), it is asked for again.
    void volumeIsReadWhenItChanges()
    {
        QTemporaryDir dir;
        const auto script = [&](const QString &name, const QByteArray &body) {
            QFile f(dir.filePath(name));
            const bool ok = f.open(QIODevice::WriteOnly) && f.write("#!/bin/sh\ncd " + dir.path().toUtf8() + "\n" + body + "\n") > 0;
            f.close();
            return ok && f.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
        };
        const auto put = [&](const char *name, const QByteArray &text) {
            QFile f(dir.filePath(QLatin1String(name)));
            QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Append));
            f.write(text);
        };
        const auto say = [&](const QByteArray &events) { // (all at once, or it could be read half written)
            put("says.new", events);
            QVERIFY(QFile::rename(dir.filePath("says.new"), dir.filePath("says")));
        };
        const auto asked = [&] {
            QFile f(dir.filePath(QStringLiteral("asked")));
            return f.open(QIODevice::ReadOnly) ? f.readAll().count('\n') : 0;
        };
        QVERIFY(script("wpctl", "echo >> asked; read v < volume; echo \"Volume: $v\""));
        // "subscribe" says what turns up in the file "says", until the file "quit" is there.
        QVERIFY(script("pactl", "[ \"$1\" = subscribe ] || exit 1\n"
                                "while [ ! -e quit ]; do [ -e says ] && /bin/cat says && /bin/rm says; /bin/sleep 0.02; done"));
        put("volume", "0.20\n");
        const auto path = qgetenv("PATH");
        auto restore = qScopeGuard([&] { qputenv("PATH", path); });
        qputenv("PATH", dir.path().toUtf8());

        MediaController mc(nullptr, new ScriptedBackend(nullptr));
        mc.setWatchSystemVolume(true);
        QTRY_COMPARE(mc.systemVolume(), 0.20);
        QTest::qWait(2300);
        QCOMPARE(asked(), 1);

        QVERIFY(QFile::remove(dir.filePath("volume")));
        put("volume", "0.70\n");
        say("Event 'change' on client #7\n"); // not about a volume
        QTest::qWait(300);
        QCOMPARE(asked(), 1);
        say("Event 'change' on sink #55\nEvent 'change' on sink #55\n");
        QTRY_COMPARE_WITH_TIMEOUT(mc.systemVolume(), 0.70, 5000);
        QCOMPARE(asked(), 2);

        // The sound server goes away: back to asking.
        put("quit", "\n");
        QTRY_VERIFY_WITH_TIMEOUT(asked() >= 3, 10000);
        mc.setWatchSystemVolume(false);
        QTRY_VERIFY(mc.findChildren<QProcess *>().isEmpty());

        // Switched off, nothing is left running.
        QVERIFY(QFile::remove(dir.filePath("quit")));
        mc.setWatchSystemVolume(true);
        QTRY_VERIFY(!mc.findChildren<QProcess *>().isEmpty());
        mc.setWatchSystemVolume(false);
        QTRY_VERIFY(mc.findChildren<QProcess *>().isEmpty());
    }

    void wheelUsesTheVolumeOfItsTarget()
    {
        QTemporaryDir dir;
        QFile tool(dir.filePath("wpctl"));
        QVERIFY(tool.open(QIODevice::WriteOnly));
        tool.write("#!/bin/sh\nif [ \"$1\" = get-volume ]; then echo 'Volume: 0.20'; else echo \"$5\" > \"$0.out\"; fi\n");
        tool.close();
        QVERIFY(tool.setPermissions(QFile::ReadOwner | QFile::ExeOwner));
        const auto path = qgetenv("PATH");
        auto restore = qScopeGuard([&] { qputenv("PATH", path); });
        qputenv("PATH", dir.path().toUtf8());
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        QVERIFY(!mc.watchSystemVolume());
        mc.changeAppVolume(-0.05);
        QTRY_VERIFY(mc.findChildren<QProcess *>().isEmpty());
        QCOMPARE(mc.systemVolume(), 0.15);
        QFile result(tool.fileName() + ".out");
        QVERIFY(result.open(QIODevice::ReadOnly));
        QCOMPARE(result.readAll().trimmed(), QByteArray("0.150"));
        mc.changeAppVolume(-0.05);
        mc.changeAppVolume(-0.05);
        QTRY_VERIFY(mc.findChildren<QProcess *>().isEmpty());
        QCOMPARE(mc.systemVolume(), 0.10);
        emit backend->playerAdded("spotify", "Spotify");
        mc.setWatchSystemVolume(true);
        mc.changeAppVolume(-0.05);
        QTRY_VERIFY(mc.findChildren<QProcess *>().isEmpty());
        QCOMPARE(mc.systemVolume(), 0.15);
        PlayerFlags flags;
        flags.canVolume = true;
        flags.volume = 0.7;
        emit backend->flagsChanged("spotify", flags);
        mc.changeAppVolume(-0.05);
        QCOMPARE(mc.appVolume(), 0.65);
        QCOMPARE(mc.systemVolume(), 0.15);
    }

    void oldStreamsNeverBecomeTheNewTarget()
    {
        QTemporaryDir dir;
        QFile tool(dir.filePath("pactl"));
        QVERIFY(tool.open(QIODevice::WriteOnly));
        tool.write("#!/bin/sh\nif [ \"$1\" = -f ]; then\n"
                   "echo '[{\"index\":1,\"properties\":{\"application.name\":\"first\"},\"volume\":{\"mono\":{\"value\":16384}}},"
                   "{\"index\":2,\"properties\":{\"application.name\":\"second\"}}]'\n"
                   "else echo \"$@\" >> \"$0.out\"; fi\n");
        tool.close();
        QVERIFY(tool.setPermissions(QFile::ReadOwner | QFile::ExeOwner));
        const auto path = qgetenv("PATH");
        auto restore = qScopeGuard([&] { qputenv("PATH", path); });
        qputenv("PATH", dir.path().toUtf8());
        AppVolume app(nullptr);
        app.setTarget("first", {}, 0);
        QSignalSpy fallback(&app, &AppVolume::noStream);
        app.changeVolume(-0.05);
        app.setTarget({}, {}, 0);
        QTRY_VERIFY(app.findChildren<QProcess *>().isEmpty());
        QVERIFY(!app.available());
        QVERIFY(fallback.isEmpty());
        app.setTarget("first", {}, 0);
        QTRY_VERIFY(app.available());
        QCOMPARE(app.volume(), 0.25);
        app.setVolume(0.8);
        app.setTarget("second", {}, 0);
        QTRY_VERIFY(app.available());
        QTest::qWait(100);
        QVERIFY(!QFile::exists(tool.fileName() + ".out"));
        app.setTarget("first", {}, 0);
        app.changeVolume(-0.05);
        QTRY_COMPARE(app.volume(), 0.20);
        QTRY_VERIFY(QFile::exists(tool.fileName() + ".out"));
    }

    void artworkDoesNotTakeOverPlayback()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        mc.setPreferredPlayer({});
        TrackInfo song;
        song.title = "One";
        for (const QString &id : {QStringLiteral("spotify"), QStringLiteral("vlc")}) {
            emit backend->playerAdded(id, id);
            emit backend->trackChanged(id, song);
            emit backend->statusChanged(id, "Playing");
            QTest::qWait(5);
        }
        QCOMPARE(mc.activePlayer(), QStringLiteral("vlc"));
        song.artUrl = "file:///cover.jpg";
        emit backend->trackChanged("spotify", song);
        QCOMPARE(mc.activePlayer(), QStringLiteral("vlc"));
        song.title = "Two";
        emit backend->trackChanged("spotify", song);
        QCOMPARE(mc.activePlayer(), QStringLiteral("spotify"));
    }

    void albumMakesAPlayingTabEligible()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        mc.setPreferredPlayer({});
        mc.setFilterSources(true);
        mc.setSourceRule("brave", "music");
        TrackInfo song;
        song.title = "One";
        for (const QString &id : {QStringLiteral("brave"), QStringLiteral("spotify")}) {
            emit backend->playerAdded(id, id);
            emit backend->trackChanged(id, song);
            emit backend->statusChanged(id, "Playing");
        }
        QCOMPARE(mc.activePlayer(), QStringLiteral("spotify"));
        song.album = "Album";
        emit backend->trackChanged("brave", song);
        QCOMPARE(mc.activePlayer(), QStringLiteral("brave"));
    }

    void whitespaceTitleIsEmpty()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        emit backend->playerAdded("spotify", "Spotify");
        TrackInfo song;
        song.title = "   ";
        emit backend->trackChanged("spotify", song);
        QVERIFY(mc.available());
        QVERIFY(mc.title().isEmpty());
    }

    void lateTimeline()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        const QString id = "spotify";
        emit backend->playerAdded(id, id);
        TrackInfo song;
        song.title = "Song";
        emit backend->trackChanged(id, song);
        emit backend->statusChanged(id, "Playing");
        PlayerFlags flags;
        flags.rate = 2;
        emit backend->flagsChanged(id, flags);
        QSignalSpy metadata(&mc, &MediaController::metadataChanged);
        emit backend->positionReported(id, 5000, 10000);
        QVERIFY(qAbs(mc.position() - 25000) < 100);
        emit backend->lengthChanged(id, 24000);
        QCOMPARE(mc.length(), 24000);
        QCOMPARE(mc.position(), 24000);
        emit backend->lengthChanged(id, 24000);
        QCOMPARE(metadata.size(), 1);
        emit backend->statusChanged(id, "Paused");
        emit backend->positionReported(id, 5000, 10000);
        QCOMPARE(mc.position(), 5000);
        emit backend->playerRemoved(id);
        emit backend->playerAdded(id, id);
        emit backend->trackChanged(id, song);
        QCOMPARE(mc.length(), 0);
    }

    void metadataAloneCanPauseAndResume()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        mc.setFilterSources(true);
        const QString id = "brave";
        mc.setSourceRule(id, "music");
        emit backend->playerAdded(id, id);
        TrackInfo song, video;
        song.title = "One";
        song.album = "Album";
        video.title = "Two";
        emit backend->trackChanged(id, song);
        emit backend->statusChanged(id, "Playing");
        PlayerFlags flags;
        flags.canSeek = true;
        emit backend->flagsChanged(id, flags);
        QSignalSpy status(&mc, &MediaController::statusChanged);
        emit backend->trackChanged(id, video);
        QCOMPARE(status.size(), 1);
        QVERIFY(!mc.playing() && !mc.canSeek());
        emit backend->trackChanged(id, song);
        QCOMPARE(status.size(), 2);
        QVERIFY(mc.playing() && mc.canSeek());
        emit backend->trackChanged(id, video);
        status.clear();
        mc.setFilterSources(false);
        QVERIFY(!status.isEmpty());
        QVERIFY(mc.playing() && mc.canSeek());
        mc.setFilterSources(true);
    }

    void visibleLyricsWaitForTheNextAnswer()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        Lyrics lyrics(nullptr);
        lyrics.setOnline(true);
        const QString id = "spotify";
        emit backend->playerAdded(id, id);
        TrackInfo song;
        song.title = "First";
        emit backend->trackChanged(id, song);
        QDir().mkpath(lyrics.cacheFolder());
        auto cached = [&lyrics](const QString &title, const QString &ext, const QByteArray &data) {
            QFile f(lyrics.cacheFolder() + "/" + Lyrics::cacheKey(title, {}, {}, 0) + ext);
            return f.open(QIODevice::WriteOnly) && f.write(data) == data.size();
        };
        QVERIFY(cached("First", ".lrc", "[00:01.00]First line"));
        QVERIFY(cached("Second", ".none", {}));
        lyrics.setActive(true);
        lyrics.lookUp(song.title, {}, {}, 0);
        QVERIFY(lyrics.found() && !lyrics.lines().isEmpty());
        QSignalSpy found(&lyrics, &Lyrics::foundChanged);
        song.title = "Second";
        emit backend->trackChanged(id, song);
        QCOMPARE(lyrics.status(), "loading");
        QVERIFY(lyrics.lines().isEmpty() && lyrics.timeline().isEmpty());
        QVERIFY(lyrics.found());
        QCOMPARE(found.count(), 0);
        QTRY_COMPARE(lyrics.status(), "notfound");
        QVERIFY(!lyrics.found());
        QCOMPARE(found.count(), 1);
        song.title = "First";
        emit backend->trackChanged(id, song);
        QCOMPARE(lyrics.status(), "loading");
        QVERIFY(!lyrics.found());
        QTRY_VERIFY(lyrics.found());
        // The source can disappear during the debounce for another song.
        song.title = "Second";
        emit backend->trackChanged(id, song);
        emit backend->playerRemoved(id);
        QCOMPARE(lyrics.status(), "idle");
        QVERIFY(!lyrics.found() && lyrics.lines().isEmpty());
        lyrics.setOnline(false);
    }

    void hiddenLyricsForgetThePreviousSong()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        Lyrics lyrics(nullptr);
        lyrics.setOnline(true);
        const QString id = "spotify";
        emit backend->playerAdded(id, id);
        TrackInfo song;
        song.title = "One";
        emit backend->trackChanged(id, song);
        const QString key = Lyrics::cacheKey(song.title, {}, {}, 0);
        QDir().mkpath(lyrics.cacheFolder());
        QFile f(lyrics.cacheFolder() + "/" + key + ".txt");
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("test");
        f.close();
        lyrics.setActive(true);
        lyrics.lookUp(song.title, {}, {}, 0);
        lyrics.setActive(false);
        emit backend->trackChanged(id, song);
        QVERIFY(lyrics.hasSong());
        song.title = "Two";
        emit backend->trackChanged(id, song);
        QVERIFY(!lyrics.hasSong());
        lyrics.adjustSongOffset(500);
        lyrics.searchAgain();
        QCOMPARE(lyrics.songOffset(), 0);
        QCOMPARE(lyrics.status(), QStringLiteral("idle"));
        QVERIFY(f.exists());
        lyrics.setOnline(false);
    }

    void staleMprisReplies()
    {
        struct SlowPlayer : QDBusVirtualObject {
            QList<QDBusMessage> pending;
            QString introspect(const QString &) const override { return {}; }
            bool handleMessage(const QDBusMessage &msg, const QDBusConnection &) override
            {
                msg.setDelayedReply(true);
                pending << msg;
                return true;
            }
        } player;
        auto bus = QDBusConnection::connectToBus(QDBusConnection::SessionBus, "slow");
        auto cleanup = qScopeGuard([&] { QDBusConnection::disconnectFromBus(bus.name()); });
        const QString path = "/org/mpris/MediaPlayer2", name = "org.mpris.MediaPlayer2.slow";
        QVERIFY(bus.registerVirtualObject(path, &player));
        QVERIFY(bus.registerService(name));
        QScopedPointer<MediaBackend> backend(createMediaBackend(nullptr));
        QSignalSpy positions(backend.data(), &MediaBackend::positionReported);
        QSignalSpy jumps(backend.data(), &MediaBackend::positionChanged);
        QSignalSpy removed(backend.data(), &MediaBackend::playerRemoved);
        QTRY_COMPARE(player.pending.size(), 2); // initial GetAll calls
        backend->refreshPosition(name);
        QTRY_COMPARE(player.pending.size(), 3);
        auto seeked = QDBusMessage::createSignal(path, "org.mpris.MediaPlayer2.Player", "Seeked");
        seeked << qlonglong(9000000);
        QVERIFY(bus.send(seeked));
        QTRY_COMPARE(jumps.size(), 1);
        QVERIFY(bus.send(player.pending.takeLast().createReply(QVariant::fromValue(QDBusVariant(qlonglong(1000000))))));
        QVERIFY(bus.unregisterService(name));
        QTRY_COMPARE(removed.size(), 1);
        QVERIFY(positions.isEmpty()); // the earlier position must not undo the seek

        FakeMpris replacement("slow", "New");
        QTRY_VERIFY(!positions.isEmpty());
        for (const auto &msg : std::as_const(player.pending))
            QVERIFY(bus.send(msg.createReply(QVariantMap{{"Position", qlonglong(1000000)}})));
        QTRY_VERIFY(backend->findChildren<QDBusPendingCallWatcher *>().isEmpty());
        for (const auto &args : positions)
            QCOMPARE(args.at(1).toLongLong(), 30000);
    }

    void discoversAndReadsMetadata()
    {
        MediaController mc(nullptr);
        mc.setPreferredPlayer({});
        FakeMpris fake("necotest1", "Fake Spotify");
        mc.setPreferredPlayer(fake.service);
        QTRY_COMPARE(mc.title(), QStringLiteral("Song by Fake Spotify"));
        QVERIFY(mc.available());
        QCOMPARE(mc.artist(), QStringLiteral("Artista A, Artista B"));
        QCOMPARE(mc.album(), QStringLiteral("Album"));
        QCOMPARE(mc.length(), qint64(200'000));
        QCOMPARE(mc.artUrl(), QStringLiteral("https://i.scdn.co/image/abc123")); // fix for old Spotify art URLs
        QTRY_COMPARE(mc.playerName(), QStringLiteral("Fake Spotify"));
        QVERIFY(mc.playing());
        QVERIFY(mc.canSeek());
        QVERIFY(mc.position() >= 30'000);
        QVERIFY(mc.players().contains(fake.service));
        mc.setPreferredPlayer({});
    }

    // The player's answers to "where are you?" arrive late and a bit off: the position shown
    // drifts onto them without ever going backwards; a seek jumps; a new speed doesn't.
    void positionStaysSmooth()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        mc.setPreferredPlayer({});
        const bool filtered = mc.filterSources();
        mc.setFilterSources(false);
        const QString id = QStringLiteral("org.mpris.MediaPlayer2.scripted");
        emit backend->playerAdded(id, QStringLiteral("Scripted"));
        TrackInfo t;
        t.title = QStringLiteral("Song");
        t.lengthMs = 300000;
        emit backend->trackChanged(id, t);
        emit backend->statusChanged(id, QStringLiteral("Playing"));
        QVERIFY(mc.playing());
        QSignalSpy jumps(&mc, &MediaController::positionJumped);
        emit backend->positionChanged(id, 60000);
        QCOMPARE(jumps.size(), 1);
        QTest::qWait(300);
        // The player says it is 80 ms behind what we show.
        const qint64 before = mc.position();
        emit backend->positionReported(id, before - 80, 0);
        QCOMPARE(jumps.size(), 1);
        qint64 last = mc.position();
        QVERIFY(last >= before);
        QElapsedTimer clock;
        clock.start();
        const qint64 reportedAt = before - 80;
        while (clock.elapsed() < 700) {
            const qint64 now = mc.position();
            QVERIFY2(now >= last, qPrintable(QStringLiteral("went back from %1 to %2").arg(last).arg(now)));
            last = now;
            QTest::qWait(5);
        }
        // Converged: within a frame of the player's own clock.
        QVERIFY(std::abs(mc.position() - (reportedAt + clock.elapsed())) < 30);

        // A second off: that is a seek, not drift.
        const qint64 far = mc.position() + 5000;
        emit backend->positionReported(id, far, 0);
        QCOMPARE(jumps.size(), 2);
        QVERIFY(std::abs(mc.position() - far) < 30);

        // Double speed counts from now on: no jump.
        const qint64 atRate = mc.position();
        PlayerFlags flags;
        flags.rate = 2.0;
        emit backend->flagsChanged(id, flags);
        QCOMPARE(mc.rate(), 2.0);
        QVERIFY(std::abs(mc.position() - atRate) < 30);
        QTest::qWait(200);
        QVERIFY(mc.position() - atRate >= 380);

        // Slowed down to a quarter: drifting back onto a player that is behind still never goes
        // backwards (the fade takes longer, as the song does).
        flags.rate = 0.25;
        emit backend->flagsChanged(id, flags);
        QTest::qWait(100);
        const qint64 slowBefore = mc.position();
        emit backend->positionReported(id, slowBefore - 300, 0);
        QCOMPARE(jumps.size(), 2);
        last = mc.position();
        QVERIFY(last >= slowBefore);
        clock.restart();
        while (clock.elapsed() < 800) {
            const qint64 now = mc.position();
            QVERIFY2(now >= last, qPrintable(QStringLiteral("slow: went back from %1 to %2").arg(last).arg(now)));
            last = now;
            QTest::qWait(5);
        }
        QVERIFY(last > slowBefore);
        mc.setFilterSources(filtered);
    }

    void controlsReachThePlayer()
    {
        MediaController mc(nullptr);
        FakeMpris fake("necotest2", "Fake Browser");
        mc.setPreferredPlayer(fake.service);
        QTRY_COMPARE(mc.activePlayer(), fake.service);
        QTRY_VERIFY(!mc.title().isEmpty());

        mc.playPause();
        QTRY_COMPARE(fake.player->playPauseCalls, 1);
        mc.next();
        QTRY_COMPARE(fake.player->nextCalls, 1);
        mc.previous();
        QTRY_COMPARE(fake.player->previousCalls, 1);
        mc.raise();
        QTRY_COMPARE(fake.root->raised, 1);

        mc.seek(90'000);
        QTRY_COMPARE(fake.player->lastSetPosition, qlonglong(90'000'000));
        QCOMPARE(fake.player->lastSetTrack, QStringLiteral("/org/necos/track/necotest2"));

        mc.toggleShuffle();
        QTRY_VERIFY(fake.player->m_shuffle);
        mc.cycleLoop();
        QTRY_COMPARE(fake.player->m_loop, QStringLiteral("Playlist"));
        mc.setPreferredPlayer({});
    }

    void seekWithoutTrackIdUsesRelativeSeek()
    {
        MediaController mc(nullptr);
        FakeMpris fake("necotest3", "No trackid");
        fake.player->m_meta["mpris:trackid"] = QVariant::fromValue(QDBusObjectPath("/org/mpris/MediaPlayer2/TrackList/NoTrack"));
        mc.setPreferredPlayer(fake.service);
        QTRY_COMPARE(mc.activePlayer(), fake.service);
        QTRY_VERIFY(!mc.title().isEmpty());
        mc.seekBy(10'000);
        QTRY_VERIFY(fake.player->lastSeekOffset > 9'000'000);
        QCOMPARE(fake.player->lastSetPosition, qlonglong(-1));
        mc.setPreferredPlayer({});
    }

    void followsPropertyChanges()
    {
        MediaController mc(nullptr);
        FakeMpris fake("necotest4", "Changeable");
        mc.setPreferredPlayer(fake.service);
        QTRY_VERIFY(mc.playing());
        fake.setStatus("Paused");
        QTRY_VERIFY(!mc.playing());

        QVariantMap meta = fake.player->m_meta;
        meta["xesam:title"] = "Faixa nova";
        fake.player->m_meta = meta;
        fake.changed({{"Metadata", meta}});
        QTRY_COMPARE(mc.title(), QStringLiteral("Faixa nova"));
        mc.setPreferredPlayer({});
    }

    void picksTheOneThatIsPlaying()
    {
        MediaController mc(nullptr);
        mc.setPreferredPlayer({});
        FakeMpris a("necotest5", "Player A");
        FakeMpris b("necotest6", "Player B");
        a.setStatus("Paused");
        QTRY_VERIFY(mc.players().contains(a.service) && mc.players().contains(b.service));
        b.setStatus("Playing");
        QTRY_COMPARE(mc.activePlayer(), b.service);
        // A starts playing later → it becomes the active one.
        QTest::qWait(20);
        a.setStatus("Playing");
        QTRY_COMPARE(mc.activePlayer(), a.service);
        // A manual preference beats everything.
        mc.setPreferredPlayer(b.service);
        QCOMPARE(mc.activePlayer(), b.service);
        mc.setPreferredPlayer({});
    }

    void playerDisappears()
    {
        MediaController mc(nullptr);
        auto *fake = new FakeMpris("necotest7", "Some");
        QTRY_VERIFY(mc.players().contains(fake->service));
        const QString service = fake->service;
        delete fake;
        QTRY_VERIFY(!mc.players().contains(service));
    }

    void sourceKeysAndMusicDetection()
    {
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.brave.instance2"), QStringLiteral("brave"));
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.firefox.instance_1_29"), QStringLiteral("firefox"));
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.spotify"), QStringLiteral("spotify"));
        // Names written the way newer apps do say who they are at the end.
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.io.bassi.Amberol"), QStringLiteral("amberol"));
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.com.github.neithern.g4music.instance42"), QStringLiteral("g4music"));
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.kdeconnect.mpris_000001"), QStringLiteral("kdeconnect"));
        QCOMPARE(SourceFilter::appKey("org.mpris.MediaPlayer2.vlc.instance1234"), QStringLiteral("vlc"));
        QCOMPARE(SourceFilter::appKey("Spotify.exe"), QStringLiteral("spotify"));               // Windows
        QCOMPARE(SourceFilter::appKey("308046B0AF4A39CB"), QStringLiteral("firefox"));          // Windows Firefox
        QCOMPARE(SourceFilter::appKey("Microsoft.ZuneMusic_8wekyb3d8bbwe!Microsoft.ZuneMusic"), QStringLiteral("mediaplayer"));
        QCOMPARE(SourceFilter::appKey("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App"), QStringLiteral("applemusic"));
        QCOMPARE(SourceFilter::appKey("Company.Radio_abc123!App"), QStringLiteral("radio"));
        QCOMPARE(SourceFilter::appKey("AmazonMobileLLC.AmazonMusic_kc6t79cpj4tp0!AmazonMobileLLC.AmazonMusic"), QStringLiteral("amazonmusic"));
        QCOMPARE(SourceFilter::appKey("SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify"), QStringLiteral("spotify"));
        QCOMPARE(SourceFilter::appKey("com.squirrel.TIDAL.TIDAL"), QStringLiteral("tidal"));
        QCOMPARE(SourceFilter::appKey("com.github.th-ch.youtube-music"), QStringLiteral("youtube-music"));
        QCOMPARE(SourceFilter::appKey("tv.plex.desktop"), QStringLiteral("plex")); // (any app could be called "desktop")
        QCOMPARE(SourceFilter::appKey("C:\\Apps\\my.own.player.exe"), QStringLiteral("my.own.player"));
        QCOMPARE(SourceFilter::appKey("Deezer.62021768415AF_q7m17pa7q8kj0!Deezer.Music"), QStringLiteral("deezer"));
        QCOMPARE(SourceFilter::appKey("Brave.UP4SEOKO3QJS4O4QBZYEEPAUCQ"), QStringLiteral("brave")); // installed for one person
        QCOMPARE(SourceFilter::appKey("Chrome.UserData.Profile1"), QStringLiteral("chrome"));
        QCOMPARE(SourceFilter::appKey("OperaSoftware.OperaWebBrowser.1577884187"), QStringLiteral("opera"));
        QCOMPARE(SourceFilter::appKey("F0DC299D809B9700"), QStringLiteral("firefox")); // made from it
        // Windows only gives the id: this is what the list of apps and {player} show.
        QCOMPARE(SourceFilter::displayName("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App"), QStringLiteral("Apple Music"));
        QCOMPARE(SourceFilter::displayName("VideoLAN.VLC_paz6r1rewnh0a!App"), QStringLiteral("VLC"));
        QCOMPARE(SourceFilter::displayName("com.squirrel.TIDAL.TIDAL"), QStringLiteral("TIDAL"));
        QCOMPARE(SourceFilter::displayName("308046B0AF4A39CB"), QStringLiteral("Firefox"));
        QCOMPARE(SourceFilter::displayName("chrome"), QStringLiteral("Chrome"));
        QCOMPARE(SourceFilter::displayName("Spotify.exe"), QStringLiteral("Spotify"));
        QCOMPARE(SourceFilter::displayName("C:\\Apps\\foobar2000.exe"), QStringLiteral("Foobar2000"));
        QCOMPARE(SourceFilter::displayName("Brave.UP4SEOKO3QJS4O4QBZYEEPAUCQ"), QStringLiteral("Brave"));
        QCOMPARE(SourceFilter::defaultRule("spotify"), SourceFilter::Always);
        QCOMPARE(SourceFilter::defaultRule("brave"), SourceFilter::MusicOnly);
        QCOMPARE(SourceFilter::defaultRule("some-new-app"), SourceFilter::MusicOnly);

        TrackInfo song{"Song", "Artist", "Album", {}, {}, {}, 0};
        TrackInfo clip{"funny cat #fyp", "someone", {}, {}, {}, {}, 0};
        TrackInfo topic{"Song", "Artist - Topic", {}, {}, {}, {}, 0};
        TrackInfo ytMusic{"Song", "Artist", {}, {}, {}, "https://music.youtube.com/watch?v=x", 0};
        TrackInfo youtube{"Song", "Artist", "Album", {}, {}, "https://www.youtube.com/watch?v=x", 0};
        QVERIFY(SourceFilter::looksLikeMusic(song));
        QVERIFY(!SourceFilter::looksLikeMusic(clip));
        QVERIFY(SourceFilter::looksLikeMusic(topic));
        QVERIFY(SourceFilter::looksLikeMusic(ytMusic));  // music site, even without an album
        QVERIFY(!SourceFilter::looksLikeMusic(youtube)); // video site, even with an album
    }

    // Version 1.4 called io.bassi.Amberol "io", and Apple Music on Windows "app": what was chosen for
    // them goes on, under the name they have now, and the old row leaves the list.
    void rulesOfVersion14()
    {
        QSettings s;
        s.remove("sources");
        s.setValue("sources/rules/io", "never");
        s.setValue("sources/names/io", "Amberol");
        s.setValue("sources/rules/app", "never");
        s.setValue("sources/names/app", "App");
        SourceFilter filter;
        const QString amberol = "org.mpris.MediaPlayer2.io.bassi.Amberol", other = "org.mpris.MediaPlayer2.io.github.other.Player2";
        filter.remember(other, "Another one"); // (it was "io" too, but the row was Amberol's)
        QVERIFY(!filter.seen().value("player2").isEmpty());
        QCOMPARE(filter.rule("player2"), SourceFilter::MusicOnly);
        QCOMPARE(filter.seen().value("io"), QStringLiteral("Amberol"));
        filter.remember(amberol, "Amberol");
        QCOMPARE(filter.rule("amberol"), SourceFilter::Never);
        QVERIFY(!filter.allows(amberol, {"Song", "Artist", "Album", {}, {}, {}, 0}));
        QVERIFY(!filter.seen().contains("io"));
        filter.remember("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App", "Apple Music");
        QCOMPARE(filter.rule("applemusic"), SourceFilter::Never);
        QVERIFY(!filter.seen().contains("app"));
        // It is saved that way, and a choice made since then isn't undone.
        filter.setRule("amberol", SourceFilter::Always);
        SourceFilter again;
        again.remember(amberol, "Amberol");
        QCOMPARE(again.rule("amberol"), SourceFilter::Always);
        QCOMPARE(again.rule("applemusic"), SourceFilter::Never);
        QCOMPARE(again.seen().size(), 3);
        s.remove("sources");
    }

    // An app is known by the start of its address until it says its name: what was chosen for it in
    // version 1.4 counts from then on.
    void rulesOfVersion14WaitForTheName()
    {
        QSettings s;
        s.remove("sources");
        s.setValue("sources/rules/io", "never");
        s.setValue("sources/names/io", "Amberol");
        const QString amberol = "org.mpris.MediaPlayer2.io.bassi.Amberol";
        for (int start = 0; start < 2; ++start) {
            auto *backend = new ScriptedBackend(nullptr);
            MediaController mc(nullptr, backend);
            emit backend->playerAdded(amberol, "io");
            QVERIFY(!s.value("sources/names/amberol").isValid() || start == 1);
            emit backend->identityChanged(amberol, "Amberol");
            TrackInfo song;
            song.title = "One";
            song.album = "Album";
            emit backend->trackChanged(amberol, song);
            emit backend->statusChanged(amberol, "Playing");
            QCOMPARE(mc.activePlayer(), start == 0 ? QString() : amberol);
            QCOMPARE(s.value("sources/names/amberol").toString(), QStringLiteral("Amberol"));
            QVERIFY(!s.contains("sources/names/io"));
            mc.setSourceRule("amberol", "always"); // chosen since: it stays
        }
        s.remove("sources");
    }

    // Two profiles of a browser were two apps in version 1.4 and are one now: no row stays behind.
    void profilesOfABrowserAreOneApp()
    {
        QSettings s;
        s.remove("sources");
        s.setValue("sources/rules/chrome.userdata.profile1", "never");
        s.setValue("sources/names/chrome.userdata.profile1", "Chrome.UserData.Profile1");
        s.setValue("sources/names/chrome", "Chrome");
        SourceFilter filter;
        filter.remember("Chrome", "Chrome");
        filter.remember("Chrome.UserData.Profile1", "Chrome");
        QCOMPARE(filter.seen().keys(), QStringList{"chrome"});
        QCOMPARE(filter.rule("chrome"), SourceFilter::defaultRule("chrome")); // what the other one plays isn't hidden
        s.remove("sources");
    }

    // On Windows the names changed more: each app brings what was chosen for it, and all the ones
    // that were just "app" bring what was chosen for that.
    void rulesOfVersion14OnWindows()
    {
        QSettings s;
        s.remove("sources");
        s.remove("autoswitch");
        s.setValue("sources/rules/com.squirrel.tidal.tidal", "never");
        s.setValue("sources/names/com.squirrel.tidal.tidal", "Com.squirrel.TIDAL.TIDAL");
        s.setValue("sources/names/amazonmobilellc.amazonmusic", "AmazonMobileLLC.AmazonMusic");
        s.setValue("sources/rules/app", "never");
        s.setValue("sources/names/app", "App");
        s.setValue("autoswitch/rules", QByteArray(R"([{"app":"com.squirrel.tidal.tidal","skin":"builtin:vu"},{"app":"app","skin":"builtin:sleeve"}])"));
        auto *backend = new ScriptedBackend(nullptr);
        {
            MediaController mc(nullptr, backend);
            const auto appears = [backend](const QString &id) { emit backend->playerAdded(id, SourceFilter::displayName(id)); };
            appears("com.squirrel.TIDAL.TIDAL");
            appears("AmazonMobileLLC.AmazonMusic_kc6t79cpj4tp0!AmazonMobileLLC.AmazonMusic");
            AutoSwitch sw(nullptr); // (made after the first apps are found, as in the app)
            QSignalSpy changed(&sw, &AutoSwitch::changed);
            appears("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App");
            appears("Company.Radio_abc123!App");
            QCOMPARE(changed.count(), 2);
            QStringList apps;
            for (const auto &v : sw.rules())
                apps << v.toMap().value("app").toString();
            QCOMPARE(apps, (QStringList{"com.squirrel.tidal.tidal", "app", "tidal", "applemusic", "radio"}));
        }
        SourceFilter again;
        QCOMPARE(again.rule("tidal"), SourceFilter::Never);
        QCOMPARE(again.rule("applemusic"), SourceFilter::Never);
        QCOMPARE(again.rule("radio"), SourceFilter::Never);
        QCOMPARE(again.rule("amazonmusic"), SourceFilter::Always); // (nothing was chosen)
        QCOMPARE(QSet<QString>(again.seen().keyBegin(), again.seen().keyEnd()), (QSet<QString>{"tidal", "amazonmusic", "applemusic", "radio"}));
        // What is chosen from now on stays.
        again.setRule("radio", SourceFilter::Always);
        again.remember("Company.Radio_abc123!App", "Radio");
        QCOMPARE(again.rule("radio"), SourceFilter::Always);
        s.remove("sources");
        s.remove("autoswitch");
    }

    // Which running program an app is: its volume and its window are looked for that way on Windows.
    void programsOfAnApp()
    {
        for (const auto &[app, program] : std::initializer_list<std::pair<const char *, const char *>>{
                 {"spotify", "Spotify"}, {"msedge", "msedge"}, {"tidal", "TIDALPlayer"}, {"tidal", "TIDAL"}, {"amazonmusic", "Amazon Music"},
                 {"mediaplayer", "Microsoft.Media.Player"}, {"deezer-desktop", "Deezer"}, {"youtube-music", "YouTube Music"}, {"firefox", "zen"}})
            QVERIFY2(SourceFilter::runs(app, program), program);
        for (const auto &[app, program] : std::initializer_list<std::pair<const char *, const char *>>{
                 {"msedge", "msedgewebview2"}, {"vivaldi", "chrome"}, {"chrome", "brave"}, {"firefox", "chrome"}, {"app", "appcenter"},
                 {"spotify", "explorer"}, {"vlc", "vlcstreamer"}, {"spotify", ""}, {"", ""}, {"", "spotify"}})
            QVERIFY2(!SourceFilter::runs(app, program), program);
    }

    // A player that says it can't jump is asked all the same (some can), but the time shown only
    // moves when it tells that it did.
    void seekingWhereItCant()
    {
        auto *backend = new ScriptedBackend(nullptr);
        MediaController mc(nullptr, backend);
        emit backend->playerAdded("vlc", "VLC");
        TrackInfo song;
        song.title = "One";
        song.lengthMs = 100000;
        emit backend->trackChanged("vlc", song);
        emit backend->statusChanged("vlc", "Paused");
        emit backend->positionReported("vlc", 20000, 0);
        QSignalSpy jumped(&mc, &MediaController::positionJumped);
        mc.seek(70000);
        QCOMPARE(mc.position(), 20000);
        QVERIFY(jumped.isEmpty());
        emit backend->positionChanged("vlc", 70000); // it did
        QCOMPARE(mc.position(), 70000);
        PlayerFlags flags;
        flags.canSeek = true;
        emit backend->flagsChanged("vlc", flags);
        mc.seekBy(-10000);
        QCOMPARE(mc.position(), 60000);
    }

    // The scenario that motivated it: your song is paused in Spotify, then a video starts in the
    // browser. The player keeps showing your song.
    // A browser has one set of media controls for all its tabs: pausing your song and opening a
    // video in another tab must not make the player lose the song (or vanish).
    void browserKeepsTheSongWhileAVideoPlays()
    {
        MediaController mc(nullptr);
        mc.setPreferredPlayer({});
        mc.setFilterSources(true);
        FakeMpris browser("brave", "Brave");
        QVariantMap song = browser.player->m_meta;
        song["xesam:title"] = "A real song";
        song["xesam:album"] = "Some Album";
        browser.player->m_meta = song;
        browser.changed({{"Metadata", song}});
        browser.setStatus("Playing");
        QTRY_COMPARE(mc.activePlayer(), browser.service);
        QTRY_COMPARE(mc.title(), QStringLiteral("A real song"));
        browser.setStatus("Paused");
        QTRY_VERIFY(!mc.playing());

        // The same browser now plays a video: the song stays on the player, paused.
        QVariantMap clip = song;
        clip.remove("xesam:album");
        clip["xesam:title"] = "funny cat compilation";
        browser.player->m_meta = clip;
        browser.changed({{"Metadata", clip}});
        browser.setStatus("Playing");
        QTest::qWait(150);
        QCOMPARE(mc.activePlayer(), browser.service);
        QCOMPARE(mc.title(), QStringLiteral("A real song"));
        QVERIFY(!mc.playing());
        QVERIFY(mc.available());
        QVERIFY(!mc.canSeek());

        // Music in another app takes over, as it would from any paused song.
        FakeMpris spotify("spotify", "Spotify");
        spotify.setStatus("Playing");
        QTRY_COMPARE(mc.activePlayer(), spotify.service);
        spotify.setStatus("Paused");
        QTest::qWait(100);

        // Back to the song in the browser: it is simply the browser's song again.
        browser.player->m_meta = song;
        browser.changed({{"Metadata", song}});
        QTRY_COMPARE(mc.activePlayer(), browser.service);
        QCOMPARE(mc.title(), QStringLiteral("A real song"));
        QTRY_VERIFY(mc.playing());

        // Filter off: the browser shows whatever it plays.
        browser.player->m_meta = clip;
        browser.changed({{"Metadata", clip}});
        QTest::qWait(100);
        QCOMPARE(mc.title(), QStringLiteral("A real song"));
        mc.setFilterSources(false);
        QTRY_COMPARE(mc.title(), QStringLiteral("funny cat compilation"));
        mc.setFilterSources(true);
    }

    void videosInTheBrowserDontTakeOver()
    {
        MediaController mc(nullptr);
        mc.setPreferredPlayer({});
        mc.setFilterSources(true);
        FakeMpris spotify("spotify", "Spotify");
        spotify.setStatus("Paused");
        QTRY_COMPARE(mc.activePlayer(), spotify.service);

        FakeMpris browser("brave", "Brave"); // ".instanceN" names are covered by sourceKeysAndMusicDetection()
        QVariantMap clip = browser.player->m_meta;
        clip.remove("xesam:album");
        clip["xesam:title"] = "funny cat compilation";
        browser.player->m_meta = clip;
        browser.changed({{"Metadata", clip}});
        browser.setStatus("Playing");
        QTRY_VERIFY(mc.players().contains(browser.service));
        QTest::qWait(150);
        QCOMPARE(mc.activePlayer(), spotify.service); // the video is ignored
        QVERIFY(!mc.allowed(browser.service));
        QVERIFY(mc.available());

        // A song in the browser (it has an album) is welcome.
        QVariantMap song = clip;
        song["xesam:album"] = "Some Album";
        song["xesam:title"] = "A real song";
        browser.player->m_meta = song;
        browser.changed({{"Metadata", song}});
        QTRY_COMPARE(mc.activePlayer(), browser.service);

        // Blocking the browser altogether.
        mc.setSourceRule("brave", "never");
        QTRY_COMPARE(mc.activePlayer(), spotify.service);
        bool listed = false;
        for (const auto &v : mc.sources()) {
            const auto m = v.toMap();
            if (m["key"] == "brave") {
                listed = true;
                QCOMPARE(m["rule"].toString(), QStringLiteral("never"));
                QVERIFY(m["present"].toBool());
            }
        }
        QVERIFY(listed);
        mc.setSourceRule("brave", "music");

        // Filter off: whatever plays wins again.
        mc.setFilterSources(false);
        QTRY_COMPARE(mc.activePlayer(), browser.service);
        mc.setFilterSources(true);
    }

    void likesAreRemembered()
    {
        MediaController mc(nullptr);
        FakeMpris fake("necotest8", "Liker");
        mc.setPreferredPlayer(fake.service);
        QTRY_VERIFY(!mc.title().isEmpty());
        const int before = mc.likedSongs().size();
        QVERIFY(!mc.liked());
        mc.toggleLike();
        QVERIFY(mc.liked());
        QCOMPARE(mc.likedSongs().size(), before + 1);
        QCOMPARE(mc.likedSongs().first().toMap().value("title").toString(), mc.title());
        {
            MediaController again(nullptr); // saved on disk
            QCOMPARE(again.likedSongs().size(), before + 1);
        }
        mc.toggleLike();
        QVERIFY(!mc.liked());
        QCOMPARE(mc.likedSongs().size(), before);
        mc.setPreferredPlayer({});
    }

    // Album art from the web that never ends (or is just huge) is dropped once it passes 8 MB,
    // instead of piling up in memory.
    void bigCoverDownloadsStopEarly()
    {
        QTcpServer server;
        QVERIFY(server.listen(QHostAddress::LocalHost));
        qint64 sent = 0;
        bool closed = false;
        connect(&server, &QTcpServer::newConnection, this, [&] {
            QTcpSocket *s = server.nextPendingConnection();
            auto pump = [s, &sent] { // an endless "image", 256 KB at a time
                static const QByteArray chunk(256 * 1024, 'x');
                while (s->property("started").toBool() && s->state() == QAbstractSocket::ConnectedState && s->bytesToWrite() < 1024 * 1024) {
                    s->write(chunk);
                    sent += chunk.size();
                }
            };
            connect(s, &QTcpSocket::readyRead, s, [s, pump] {
                s->readAll();
                if (!s->property("started").toBool()) {
                    s->write("HTTP/1.1 200 OK\r\nContent-Type: image/jpeg\r\nConnection: close\r\n\r\n");
                    s->setProperty("started", true);
                    pump();
                }
            });
            connect(s, &QTcpSocket::bytesWritten, s, pump);
            connect(s, &QTcpSocket::disconnected, s, [&closed] { closed = true; });
        });
        MediaController mc(nullptr);
        FakeMpris fake("necotest9", "Big Art");
        fake.player->m_meta["mpris:artUrl"] = QStringLiteral("http://127.0.0.1:%1/huge.jpg").arg(server.serverPort());
        mc.setPreferredPlayer(fake.service);
        QElapsedTimer t;
        t.start();
        QTRY_VERIFY_WITH_TIMEOUT(closed, 15000);
        QVERIFY2(t.elapsed() < 6000, "stopped by its size, not by the 8 s transfer timeout");
        QVERIFY2(sent < 24 * 1024 * 1024, qPrintable(QString::number(sent)));
        mc.setPreferredPlayer({});
    }

    void localCoverCanChange()
    {
        QTemporaryDir dir;
        const auto path = dir.filePath("cover.png");
        const auto url = QUrl::fromLocalFile(path);
        QImage image(40, 40, QImage::Format_RGB32);
        image.fill(Qt::red);
        QVERIFY(image.save(path));
        const auto red = MediaController::colorsOf(url);
        image.fill(Qt::blue);
        QVERIFY(image.save(path));
        QVERIFY(MediaController::colorsOf(url) != red);
    }

    void paletteFromCover()
    {
        QImage red(40, 40, QImage::Format_ARGB32);
        red.fill(QColor(220, 30, 40));
        auto p = MediaController::paletteFromImage(red);
        QVERIFY(qAbs(p.main.hsvHue() - 357) < 12 || p.main.hsvHue() < 8);
        QCOMPARE(p.text, QColor(Qt::white));
        QVERIFY(p.dark.valueF() < 0.2);
        QVERIFY(p.light.valueF() > 0.9);
        // Medium colors: the one of the two that reads better, not white by habit.
        for (const QColor &c : {QColor(230, 120, 40), QColor(90, 170, 120), QColor(200, 150, 190)}) {
            QImage plain(40, 40, QImage::Format_ARGB32);
            plain.fill(c);
            QCOMPARE(MediaController::paletteFromImage(plain).text, QColor(0x15, 0x13, 0x1b));
        }

        QImage two(40, 40, QImage::Format_ARGB32);
        two.fill(QColor(30, 60, 220));
        for (int y = 0; y < 15; ++y)
            for (int x = 0; x < 40; ++x)
                two.setPixelColor(x, y, QColor(250, 210, 40));
        p = MediaController::paletteFromImage(two);
        double dh = qAbs(p.main.hsvHueF() - p.second.hsvHueF());
        QVERIFY(std::min(dh, 1 - dh) > 0.1); // the second color differs from the first

        QImage gray(10, 10, QImage::Format_ARGB32);
        gray.fill(QColor(128, 128, 128));
        p = MediaController::paletteFromImage(gray);
        QVERIFY(p.main.hsvSaturationF() < 0.15);

        // What a print of it calls black and white: its own darkest and lightest parts, but a plain
        // cover stays plain (black black, white white, and gray gray).
        const auto near = [](const QPointF &t, double low, double high) { return qAbs(t.x() - low) < 0.03 && qAbs(t.y() - high) < 0.03; };
        QVERIFY(near(p.tones, 0.25, 0.75));
        QVERIFY(near(MediaController::defaultPalette().tones, 0, 1));
        QImage ramp(40, 40, QImage::Format_ARGB32);
        for (int y = 0; y < 40; ++y)
            for (int x = 0; x < 40; ++x)
                ramp.setPixelColor(x, y, QColor(40 + x * 4, 40 + x * 4, 40 + x * 4));
        QVERIFY(near(MediaController::paletteFromImage(ramp).tones, 0.16, 0.77));
        gray.fill(QColor(4, 4, 4));
        QVERIFY(near(MediaController::paletteFromImage(gray).tones, 0, 0.5));
        gray.fill(QColor(252, 252, 252));
        QVERIFY(near(MediaController::paletteFromImage(gray).tones, 0.5, 1));

        // A black cover is never quite #000000: what little color is in it is noise, and stays unseen.
        QImage black(40, 40, QImage::Format_ARGB32);
        black.fill(QColor(6, 6, 7));
        p = MediaController::paletteFromImage(black);
        for (const QColor &c : {p.main, p.second, p.dark, p.light})
            QVERIFY2(c.hsvSaturationF() < 0.05, qPrintable(c.name()));
        // A dark blue one is blue, and a small red mark on black is what the player takes its color from.
        black.fill(QColor(10, 16, 48));
        QVERIFY(qAbs(MediaController::paletteFromImage(black).main.hsvHue() - 231) < 12);
        QVERIFY(MediaController::paletteFromImage(black).main.hsvSaturationF() > 0.7);
        black.fill(QColor(6, 6, 7));
        for (int y = 14; y < 26; ++y)
            for (int x = 14; x < 26; ++x)
                black.setPixelColor(x, y, QColor(210, 30, 36));
        p = MediaController::paletteFromImage(black);
        QVERIFY(p.main.hsvHue() > 345 || p.main.hsvHue() < 15);
        QCOMPARE(MediaController::paletteFromImage(QImage()).main, MediaController::defaultPalette().main);
    }
};

QTEST_GUILESS_MAIN(TstMedia)
#include "tst_media.moc"
