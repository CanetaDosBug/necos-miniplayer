// Tests media control against FAKE MPRIS players on D-Bus: the same protocol that
// Spotify, Firefox, Chrome/Brave (YouTube, YT Music…) and VLC speak.
#include "mediacontroller.h"

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QImage>
#include <QStandardPaths>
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
        : conn(QDBusConnection::connectToBus(QDBusConnection::SessionBus, "fake-" + suffix))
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
