// Tests media control against FAKE MPRIS players on D-Bus: the same protocol that
// Spotify, Firefox, Chrome/Brave (YouTube, YT Music…) and VLC speak.
#include "mediacontroller.h"
#include "sourcefilter.h"

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QImage>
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
        QCOMPARE(SourceFilter::appKey("Spotify.exe"), QStringLiteral("spotify"));               // Windows
        QCOMPARE(SourceFilter::appKey("308046B0AF4A39CB"), QStringLiteral("firefox"));          // Windows Firefox
        QCOMPARE(SourceFilter::appKey("Microsoft.ZuneMusic_8wekyb3d8bbwe!Microsoft.ZuneMusic"), QStringLiteral("mediaplayer"));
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

    void paletteFromCover()
    {
        QImage red(40, 40, QImage::Format_ARGB32);
        red.fill(QColor(220, 30, 40));
        auto p = MediaController::paletteFromImage(red);
        QVERIFY(qAbs(p.main.hsvHue() - 357) < 12 || p.main.hsvHue() < 8);
        QCOMPARE(p.text, QColor(Qt::white));
        QVERIFY(p.dark.valueF() < 0.2);
        QVERIFY(p.light.valueF() > 0.9);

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
        QCOMPARE(MediaController::paletteFromImage(QImage()).main, MediaController::defaultPalette().main);
    }
};

QTEST_GUILESS_MAIN(TstMedia)
#include "tst_media.moc"
