// The browser extension's bridge: who may connect, pairing, a tab's shuffle / repeat / ♥ reaching
// the player, the player's buttons reaching the tab, and the player's look for the sites.
#include "browserbridge.h"
#include "mediacontroller.h"

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QStandardPaths>
#include <QWebSocket>
#include <QtTest>

namespace {
// A browser playing a song: what MPRIS tells about Brave (no shuffle, no repeat).
class FakeBackend : public MediaBackend
{
    Q_OBJECT
public:
    explicit FakeBackend(QObject *parent) : MediaBackend(parent) {}
    void playPause(const QString &) override {}
    void next(const QString &) override {}
    void previous(const QString &) override {}
    void seek(const QString &, qint64, qint64, const QString &) override {}
    void setShuffle(const QString &, bool) override { ++shuffleCalls; }
    void setLoop(const QString &, const QString &) override { ++loopCalls; }
    void setVolume(const QString &, double) override {}
    void raise(const QString &) override {}
    void refreshPosition(const QString &) override {}
    int shuffleCalls = 0, loopCalls = 0;

    void play(const QString &id, const QString &title, const QString &artist, bool canShuffle = false)
    {
        emit playerAdded(id, QStringLiteral("Brave"));
        TrackInfo t;
        t.title = title;
        t.artist = artist;
        t.album = QStringLiteral("Album");
        t.url = QStringLiteral("https://open.spotify.com/");
        emit trackChanged(id, t);
        emit statusChanged(id, QStringLiteral("Playing"));
        PlayerFlags f;
        f.canShuffle = f.canLoop = canShuffle;
        emit flagsChanged(id, f);
    }
};

// The extension's side of the WebSocket.
class Client : public QObject
{
    Q_OBJECT
public:
    explicit Client(const QString &origin) : socket(origin)
    {
        connect(&socket, &QWebSocket::textMessageReceived, this, [this](const QString &t) {
            received << QJsonDocument::fromJson(t.toUtf8()).object();
        });
    }
    bool open(int port)
    {
        socket.open(QUrl(QStringLiteral("ws://127.0.0.1:%1").arg(port)));
        return QTest::qWaitFor([this] { return socket.state() == QAbstractSocket::ConnectedState; }, 3000);
    }
    void send(const QJsonObject &o) { socket.sendTextMessage(QString::fromUtf8(QJsonDocument(o).toJson(QJsonDocument::Compact))); }
    // The next message of this type (waits for it).
    QJsonObject take(const QString &type)
    {
        QJsonObject found;
        QTest::qWaitFor([&] {
            for (int i = 0; i < received.size(); ++i) {
                if (received[i].value(QStringLiteral("t")).toString() == type) {
                    found = received.takeAt(i);
                    return true;
                }
            }
            return false;
        }, 3000);
        return found;
    }
    QWebSocket socket;
    QList<QJsonObject> received;
};

QJsonObject tab(const QString &title, const QString &artist, const QJsonValue &shuffle, const QJsonValue &repeat, const QJsonValue &liked)
{
    return {{QStringLiteral("t"), QStringLiteral("tab")}, {QStringLiteral("tab"), 7}, {QStringLiteral("site"), QStringLiteral("spotify")},
            {QStringLiteral("title"), title}, {QStringLiteral("artist"), artist}, {QStringLiteral("playing"), true},
            {QStringLiteral("shuffle"), shuffle}, {QStringLiteral("repeat"), repeat}, {QStringLiteral("liked"), liked}};
}
} // namespace

class TstBridge : public QObject
{
    Q_OBJECT

    // A client paired with the bridge (with the code shown in Settings).
    static void pair(Client &c, BrowserBridge &bridge)
    {
        QVERIFY(c.open(bridge.port()));
        c.send({{QStringLiteral("t"), QStringLiteral("pair")}, {QStringLiteral("code"), bridge.pairingCode()},
                {QStringLiteral("browser"), QStringLiteral("Brave")}});
        QVERIFY(!c.take(QStringLiteral("paired")).value(QStringLiteral("token")).toString().isEmpty());
    }

private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test-bridge"));
    }
    void init() { QSettings().clear(); }

    void onlyExtensionsGetIn()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        QVERIFY(bridge.listening());
        // A web page's script can open a WebSocket to 127.0.0.1, but with its site's origin.
        Client page(QStringLiteral("https://evil.example"));
        QVERIFY(!page.open(bridge.port()));
        Client noOrigin(QString{});
        QVERIFY(!noOrigin.open(bridge.port()));
        Client ext(QStringLiteral("chrome-extension://abcdefghijklmnop"));
        QVERIFY(ext.open(bridge.port()));
    }

    void pairingWithCode()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("moz-extension://1234"));
        QVERIFY(c.open(bridge.port()));
        c.send({{QStringLiteral("t"), QStringLiteral("hello")}, {QStringLiteral("browser"), QStringLiteral("Firefox")}});
        QCOMPARE(c.take(QStringLiteral("welcome")).value(QStringLiteral("paired")).toBool(), false);
        // Not paired: what it says about tabs is ignored.
        c.send(tab(QStringLiteral("Song"), QStringLiteral("Artist"), true, QStringLiteral("None"), false));
        QTest::qWait(100);
        TrackInfo song;
        song.title = QStringLiteral("Song");
        song.artist = QStringLiteral("Artist");
        QVERIFY(!bridge.match(song));

        const QString code = bridge.pairingCode();
        c.send({{QStringLiteral("t"), QStringLiteral("pair")}, {QStringLiteral("code"), QStringLiteral("not-it")}});
        QVERIFY(!c.take(QStringLiteral("pair-failed")).isEmpty());
        c.send({{QStringLiteral("t"), QStringLiteral("pair")}, {QStringLiteral("code"), code}, {QStringLiteral("browser"), QStringLiteral("Firefox")}});
        const QString token = c.take(QStringLiteral("paired")).value(QStringLiteral("token")).toString();
        QVERIFY(token.size() >= 32);
        QVERIFY(bridge.pairingCode() != code); // a code pairs once
        QCOMPARE(bridge.browsers(), QStringList{QStringLiteral("Firefox")});
        QCOMPARE(bridge.pairedCount(), 1);

        // Next time the token is enough.
        Client again(QStringLiteral("moz-extension://1234"));
        QVERIFY(again.open(bridge.port()));
        again.send({{QStringLiteral("t"), QStringLiteral("hello")}, {QStringLiteral("token"), token}});
        QCOMPARE(again.take(QStringLiteral("welcome")).value(QStringLiteral("paired")).toBool(), true);
        // A made-up token isn't.
        Client guess(QStringLiteral("moz-extension://1234"));
        QVERIFY(guess.open(bridge.port()));
        guess.send({{QStringLiteral("t"), QStringLiteral("hello")}, {QStringLiteral("token"), QString(64, QLatin1Char('a'))}});
        QCOMPARE(guess.take(QStringLiteral("welcome")).value(QStringLiteral("paired")).toBool(), false);

        bridge.forgetBrowsers();
        QCOMPARE(bridge.pairedCount(), 0);
    }

    void tooManyWrongCodes()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://x"));
        QVERIFY(c.open(bridge.port()));
        const QString code = bridge.pairingCode();
        for (int i = 0; i < 5; ++i) {
            c.send({{QStringLiteral("t"), QStringLiteral("pair")}, {QStringLiteral("code"), QStringLiteral("000000")}});
            c.take(QStringLiteral("pair-failed"));
        }
        QVERIFY(bridge.pairingCode() != code); // guessing made a new one
    }

    void browserGetsShuffleRepeatAndLike()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
        const QString brave = QStringLiteral("org.mpris.MediaPlayer2.brave.instance42");
        backend->play(brave, QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"));
        QTRY_VERIFY(media.available());
        // Without the extension: no shuffle or repeat to offer, and the ♥ only keeps the list here.
        QVERIFY(!media.canShuffle());
        QVERIFY(!media.canLoop());
        QVERIFY(media.needsExtension());
        QVERIFY(!media.likesInApp());
        media.toggleShuffle();
        QCOMPARE(backend->shuffleCalls, 0); // never sent to a player that ignores it
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge);
        c.send(tab(QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"), true, QStringLiteral("Track"), false));
        QTRY_VERIFY(media.canShuffle());
        QVERIFY(media.canLoop());
        QVERIFY(!media.needsExtension());
        QVERIFY(media.likesInApp());
        QCOMPARE(media.shuffle(), true);
        QCOMPARE(media.loopStatus(), QStringLiteral("Track"));
        QCOMPARE(media.liked(), false);

        media.toggleShuffle();
        QJsonObject cmd = c.take(QStringLiteral("cmd"));
        QCOMPARE(cmd.value(QStringLiteral("action")).toString(), QStringLiteral("shuffle"));
        QCOMPARE(cmd.value(QStringLiteral("value")).toBool(), false);
        QCOMPARE(cmd.value(QStringLiteral("tab")).toString(), QStringLiteral("7"));
        media.cycleLoop();
        cmd = c.take(QStringLiteral("cmd"));
        QCOMPARE(cmd.value(QStringLiteral("action")).toString(), QStringLiteral("repeat"));
        QCOMPARE(cmd.value(QStringLiteral("value")).toString(), QStringLiteral("None"));
        QCOMPARE(backend->shuffleCalls + backend->loopCalls, 0);

        // ♥: liked on the site, and kept in the list here too.
        const int before = media.likedSongs().size();
        media.toggleLike();
        cmd = c.take(QStringLiteral("cmd"));
        QCOMPARE(cmd.value(QStringLiteral("action")).toString(), QStringLiteral("like"));
        QCOMPARE(cmd.value(QStringLiteral("value")).toBool(), true);
        QCOMPARE(media.likedSongs().size(), before + 1);
        // The site says it's liked now: the player shows it.
        c.send(tab(QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"), false, QStringLiteral("None"), true));
        QTRY_VERIFY(media.liked());
        media.toggleLike();
        QCOMPARE(c.take(QStringLiteral("cmd")).value(QStringLiteral("value")).toBool(), false);
        QCOMPARE(media.likedSongs().size(), before);

        // Another song in the tab: the player's song isn't that tab's any more.
        c.send(tab(QStringLiteral("Something else"), QStringLiteral("Other"), true, QStringLiteral("None"), true));
        QTRY_VERIFY(media.needsExtension());
        QVERIFY(!media.canShuffle());
        // The tab closes: same.
        c.send(tab(QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"), true, QStringLiteral("None"), true));
        QTRY_VERIFY(media.canShuffle());
        c.send({{QStringLiteral("t"), QStringLiteral("gone")}, {QStringLiteral("tab"), 7}});
        QTRY_VERIFY(!media.canShuffle());
    }

    void musicAppsKeepTheirOwnControls()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        BrowserBridge bridge(nullptr, 0);
        media.setBridge(&bridge);
        backend->play(QStringLiteral("org.mpris.MediaPlayer2.spotify"), QStringLiteral("Song"), QStringLiteral("Artist"), true);
        QTRY_VERIFY(media.available());
        QVERIFY(media.canShuffle());
        QVERIFY(!media.needsExtension());
        media.toggleShuffle();
        media.cycleLoop();
        QCOMPARE(backend->shuffleCalls, 1);
        QCOMPARE(backend->loopCalls, 1);
    }

    void matchingIgnoresSmallDifferences()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge);
        c.send(tab(QStringLiteral("Café  del Mar!"), QStringLiteral("Energy 52, Someone"), true, QStringLiteral("None"), false));
        TrackInfo t;
        t.title = QStringLiteral("café del mar");
        t.artist = QStringLiteral("Energy 52");
        QTRY_VERIFY(bridge.match(t));
        t.artist = QStringLiteral("A different artist");
        QVERIFY(!bridge.match(t));
    }

    void themeFromPlayer()
    {
        QFile f(QStringLiteral(":/skins/synthwave.neco"));
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QJsonObject theme = BrowserBridge::themeFromSkin(QJsonDocument::fromJson(f.readAll()).object());
        QVERIFY(theme.value(QStringLiteral("dark")).toBool());
        for (const char *key : {"base", "bg", "surface", "highlight", "text", "subtext", "accent", "accentText"})
            QVERIFY2(QColor(theme.value(QLatin1String(key)).toString()).isValid(), key);
        QCOMPARE(theme.value(QStringLiteral("font")).toString(), QStringLiteral("Pacifico"));
        QVERIFY(theme.value(QStringLiteral("fontData")).toString().size() > 1000);
        // A light player: dark text, readable.
        QFile light(QStringLiteral(":/skins/fluffy-cloud.neco"));
        QVERIFY(light.open(QIODevice::ReadOnly));
        const QJsonObject t2 = BrowserBridge::themeFromSkin(QJsonDocument::fromJson(light.readAll()).object());
        QVERIFY(!t2.value(QStringLiteral("dark")).toBool());
        QVERIFY(QColor(t2.value(QStringLiteral("text")).toString()).lightnessF() < 0.5);
        // Album colors ("auto:…") come from the song.
        const QJsonObject autoSkin{{QStringLiteral("elements"), QJsonArray{QJsonObject{
            {QStringLiteral("type"), QStringLiteral("frame")}, {QStringLiteral("w"), 100}, {QStringLiteral("h"), 50},
            {QStringLiteral("props"), QJsonObject{{QStringLiteral("fillType"), QStringLiteral("solid")}, {QStringLiteral("fill"), QStringLiteral("auto:dark")}}}}}}};
        const QJsonObject t3 = BrowserBridge::themeFromSkin(autoSkin, {{QStringLiteral("dark"), QStringLiteral("#102030")}});
        QCOMPARE(t3.value(QStringLiteral("bg")).toString(), QStringLiteral("#102030"));
        QVERIFY(BrowserBridge::themeFromSkin({}).isEmpty());
    }
};

QTEST_MAIN(TstBridge)
#include "tst_bridge.moc"
