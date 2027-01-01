// The browser extension's bridge: who may connect, pairing, a tab's shuffle / repeat / ♥ reaching
// the player, the player's buttons reaching the tab, and the player's look for the sites.
#include "browserbridge.h"
#include "mediacontroller.h"
#include "skinmanager.h"

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMessageAuthenticationCode>
#include <QSettings>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QWebSocket>
#include <QtTest>
#include <memory>
#include <vector>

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
    void refreshPosition(const QString &) override { ++reports; }
    void setLiked(const QString &, bool) override { ++likes; }
    int reports = 0, likes = 0;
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
        QJsonObject found; // (empty when none came)
        (void)QTest::qWaitFor([&] {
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
    // Says hello with a token it got before, the way the extension does. Returns the app's answer,
    // once both sides have shown they know the token without saying it.
    QJsonObject hello(const QString &token, const QString &browser)
    {
        const QByteArray key = QCryptographicHash::hash(token.toUtf8(), QCryptographicHash::Sha256).toHex();
        const auto sign = [&key](const QString &text) {
            return QString::fromLatin1(QMessageAuthenticationCode::hash(text.toUtf8(), key, QCryptographicHash::Sha256).toHex());
        };
        const QString mine(64, QLatin1Char('1'));
        send({{QStringLiteral("t"), QStringLiteral("hello")}, {QStringLiteral("browser"), browser},
              {QStringLiteral("id"), sign(QStringLiteral("id"))}, {QStringLiteral("nonce"), mine}});
        const QJsonObject answer = take(QStringLiteral("welcome"));
        const QString nonces = mine + QLatin1Char(' ') + answer.value(QStringLiteral("nonce")).toString();
        if (answer.value(QStringLiteral("proof")).toString() == sign(QStringLiteral("app ") + nonces))
            send({{QStringLiteral("t"), QStringLiteral("proof")}, {QStringLiteral("proof"), sign(QStringLiteral("browser ") + nonces)}});
        return answer;
    }
    QWebSocket socket;
    QList<QJsonObject> received;
};

QJsonObject tab(const QString &title, const QString &artist, const QJsonValue &shuffle, const QJsonValue &repeat, const QJsonValue &liked,
                int id = 7, const QString &site = QStringLiteral("spotify"), bool playing = true)
{
    return {{QStringLiteral("t"), QStringLiteral("tab")}, {QStringLiteral("tab"), id}, {QStringLiteral("site"), site},
            {QStringLiteral("url"), QStringLiteral("https://open.spotify.com/")},
            {QStringLiteral("title"), title}, {QStringLiteral("artist"), artist}, {QStringLiteral("playing"), playing},
            {QStringLiteral("position"), 61000}, {QStringLiteral("length"), 180000}, {QStringLiteral("canSeek"), true},
            {QStringLiteral("volume"), 0.4}, {QStringLiteral("muted"), false},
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
        Client malformed(QStringLiteral("chrome-extension:///missing-host"));
        QVERIFY(!malformed.open(bridge.port()));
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
        QCOMPARE(again.hello(token, QStringLiteral("Firefox")).value(QStringLiteral("paired")).toBool(), true);
        QVERIFY(!again.take(QStringLiteral("theme")).isEmpty()); // it is in
        // A made-up token isn't.
        Client guess(QStringLiteral("moz-extension://1234"));
        QVERIFY(guess.open(bridge.port()));
        QCOMPARE(guess.hello(QString(64, QLatin1Char('a')), QStringLiteral("Firefox")).value(QStringLiteral("paired")).toBool(), false);
        // Nor is knowing its id (it was on the wire): without the proof nothing it says counts.
        Client copy(QStringLiteral("moz-extension://1234"));
        QVERIFY(copy.open(bridge.port()));
        const QByteArray key = QCryptographicHash::hash(token.toUtf8(), QCryptographicHash::Sha256).toHex();
        copy.send({{QStringLiteral("t"), QStringLiteral("hello")}, {QStringLiteral("nonce"), QString(64, QLatin1Char('2'))},
                   {QStringLiteral("id"), QString::fromLatin1(QMessageAuthenticationCode::hash("id", key, QCryptographicHash::Sha256).toHex())}});
        const QJsonObject answer = copy.take(QStringLiteral("welcome"));
        QVERIFY(answer.value(QStringLiteral("paired")).toBool());
        copy.send(tab(QStringLiteral("Song"), QStringLiteral("Artist"), true, QStringLiteral("None"), false));
        copy.send({{QStringLiteral("t"), QStringLiteral("proof")}, {QStringLiteral("proof"), answer.value(QStringLiteral("proof"))}});
        QTRY_COMPARE(copy.socket.state(), QAbstractSocket::UnconnectedState);
        QVERIFY(!bridge.match(song));
        QCOMPARE(bridge.browsers().size(), 1);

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

    void tabsArePlayersOfTheirOwn()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
        const QString brave = QStringLiteral("org.mpris.MediaPlayer2.brave.instance42");
        backend->play(brave, QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"));
        QTRY_VERIFY(media.available());
        // Without the extension: the browser's one system player, no shuffle or repeat to offer,
        // and the ♥ only keeps the list here.
        QCOMPARE(media.activePlayer(), brave);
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
        pair(c, bridge); // as "Brave"
        c.send(tab(QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"), true, QStringLiteral("Track"), false));
        // The tab is a player of its own, and stands for the browser's system player.
        QTRY_VERIFY(media.activePlayer().startsWith(QStringLiteral("neco-tab:brave/")));
        QVERIFY(!media.allowed(brave));
        QCOMPARE(media.playerName(), QStringLiteral("Spotify (Brave)"));
        QCOMPARE(media.title(), QStringLiteral("Bad Habit"));
        QCOMPARE(media.length(), 180000);
        QVERIFY(media.position() >= 61000);
        QVERIFY(media.canShuffle());
        QVERIFY(media.canLoop());
        QVERIFY(media.canSeek());
        QVERIFY(!media.needsExtension());
        QVERIFY(media.likesInApp());
        QCOMPARE(media.shuffle(), true);
        QCOMPARE(media.loopStatus(), QStringLiteral("Track"));
        QCOMPARE(media.liked(), false);
        const QString spotifyTab = media.activePlayer();

        auto expect = [&c](const char *action, const QJsonValue &value, const QString &tabId = QStringLiteral("7")) {
            QJsonObject cmd = c.take(QStringLiteral("cmd"));
            while (cmd.value(QStringLiteral("action")) == QStringLiteral("report")) // the app asking where the song is
                cmd = c.take(QStringLiteral("cmd"));
            QCOMPARE(cmd.value(QStringLiteral("action")).toString(), QLatin1String(action));
            QCOMPARE(cmd.value(QStringLiteral("tab")).toString(), tabId);
            if (!value.isUndefined())
                QCOMPARE(cmd.value(QStringLiteral("value")), value);
            // What is meant for one song says which.
            const bool forSong = qstrcmp(action, "like") == 0 || qstrcmp(action, "seek") == 0;
            QCOMPARE(cmd.value(QStringLiteral("title")).toString(), forSong ? QStringLiteral("Bad Habit") : QString());
        };
        media.toggleShuffle();
        expect("shuffle", false);
        media.cycleLoop();
        expect("repeat", QStringLiteral("None"));
        media.playPause();
        expect("playpause", QJsonValue::Undefined);
        media.next();
        expect("next", QJsonValue::Undefined);
        media.seek(90000);
        expect("seek", 90000);
        QCOMPARE(backend->shuffleCalls + backend->loopCalls, 0);

        // The volume controls are the site's own volume.
        QVERIFY(media.appVolumeAvailable());
        QCOMPARE(media.appVolume(), 0.4);
        media.setAppVolume(0.7);
        expect("volume", 0.7);
        QCOMPARE(media.appVolume(), 0.7);
        media.toggleAppMute();
        expect("mute", true);
        QVERIFY(media.appMuted());

        // ♥: liked on the site (shown right away), and kept in the list here too.
        const int before = media.likedSongs().size();
        media.toggleLike();
        expect("like", true);
        QVERIFY(media.liked());
        QCOMPARE(media.likedSongs().size(), before);
        // The site says it's liked now.
        c.send(tab(QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"), false, QStringLiteral("None"), true));
        QTRY_COMPARE(media.shuffle(), false);
        QVERIFY(media.liked());
        QCOMPARE(media.likedSongs().size(), before + 1);
        media.toggleLike();
        expect("like", false);
        QVERIFY(!media.liked());
        c.send(tab(QStringLiteral("Bad Habit"), QStringLiteral("Steve Lacy"), false, QStringLiteral("None"), false));
        QTRY_COMPARE(media.likedSongs().size(), before);

        // A second tab (YouTube Music, paused): listed, and picked by hand.
        c.send(tab(QStringLiteral("Other song"), QStringLiteral("Other"), false, QStringLiteral("Playlist"), true, 8,
                   QStringLiteral("ytmusic"), false));
        QTRY_COMPARE(media.players().size(), 3); // Brave's system player, two tabs
        QVERIFY(media.playerNames().contains(QStringLiteral("YouTube Music (Brave)")));
        QCOMPARE(media.activePlayer(), spotifyTab); // the playing one wins on its own
        QString ytTab;
        for (const auto &id : media.players()) {
            if (id.endsWith(QLatin1String("/8")))
                ytTab = id;
        }
        media.setPreferredPlayer(ytTab);
        QCOMPARE(media.activePlayer(), ytTab);
        QCOMPARE(media.title(), QStringLiteral("Other song"));
        media.playPause();
        expect("playpause", QJsonValue::Undefined, QStringLiteral("8"));
        media.raise();
        expect("raise", QJsonValue::Undefined, QStringLiteral("8"));

        // The tab closes: back to the playing one; with no tab left, the browser's player again.
        c.send({{QStringLiteral("t"), QStringLiteral("gone")}, {QStringLiteral("tab"), 8}});
        QTRY_COMPARE(media.activePlayer(), spotifyTab);
        c.send({{QStringLiteral("t"), QStringLiteral("gone")}, {QStringLiteral("tab"), 7}});
        QTRY_COMPARE(media.activePlayer(), brave);
        QVERIFY(media.needsExtension());
        media.setPreferredPlayer({});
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

    static void sendCode(Client &c, const QString &code)
    {
        c.send({{QStringLiteral("t"), QStringLiteral("pair")}, {QStringLiteral("code"), code}, {QStringLiteral("browser"), QStringLiteral("Brave")}});
    }

    // Guessing over many connections: after five wrong codes nobody pairs for a while.
    void reconnectingDoesNotGiveMoreGuesses()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        for (int i = 0; i < 5; ++i) {
            Client c(QStringLiteral("chrome-extension://x"));
            QVERIFY(c.open(bridge.port()));
            sendCode(c, QStringLiteral("x"));
            QVERIFY(!c.take(QStringLiteral("pair-failed")).isEmpty());
        }
        Client next(QStringLiteral("chrome-extension://x"));
        QVERIFY(next.open(bridge.port()));
        sendCode(next, bridge.pairingCode()); // even the right one waits
        QVERIFY(!next.take(QStringLiteral("pair-failed")).isEmpty());
        QCOMPARE(bridge.pairedCount(), 0);
        bridge.newPairingCode(); // the person asks for a new code: no more waiting
        sendCode(next, bridge.pairingCode());
        QVERIFY(!next.take(QStringLiteral("paired")).isEmpty());
    }

    void waitingConnectionsAreLimited()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        std::vector<std::unique_ptr<Client>> idle;
        for (int i = 0; i < 30; ++i) {
            idle.push_back(std::make_unique<Client>(QStringLiteral("chrome-extension://x")));
            QVERIFY(idle.back()->open(bridge.port()));
        }
        auto open = [&idle] {
            return std::count_if(idle.begin(), idle.end(),
                                 [](const auto &c) { return c->socket.state() == QAbstractSocket::ConnectedState; });
        };
        QTRY_COMPARE(open(), 8);
        // …and the extension still gets in.
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge);
    }

    void reconnectingBrowserShowsItsTabsOnce()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client first(QStringLiteral("chrome-extension://abc"));
        QVERIFY(first.open(bridge.port()));
        sendCode(first, bridge.pairingCode());
        const QString token = first.take(QStringLiteral("paired")).value(QStringLiteral("token")).toString();
        first.send(tab(QStringLiteral("Song"), QStringLiteral("Artist"), false, QStringLiteral("None"), false));
        QTRY_COMPARE(media.players().size(), 1);
        media.setPreferredPlayer(media.players().constFirst());
        const QString oldId = media.preferredPlayer();

        // The same browser again while the old connection lingers.
        Client again(QStringLiteral("chrome-extension://abc"));
        QVERIFY(again.open(bridge.port()));
        QVERIFY(again.hello(token, QStringLiteral("Brave")).value(QStringLiteral("paired")).toBool());
        again.send(tab(QStringLiteral("Song"), QStringLiteral("Artist"), false, QStringLiteral("None"), false));
        again.send(tab(QStringLiteral("Other"), QStringLiteral("Other"), false, QStringLiteral("None"), false, 8, QStringLiteral("ytmusic")));
        QTRY_COMPARE(media.players().size(), 2);
        QCOMPARE(bridge.browsers().size(), 1);
        // The picked player is followed to its new id, and is what is kept for next time.
        QVERIFY(media.preferredPlayer() != oldId);
        QCOMPARE(media.playerNames().value(media.players().indexOf(media.preferredPlayer())), QStringLiteral("Spotify (Brave)"));
        QCOMPARE(QSettings().value(QStringLiteral("media/preferred")).toString(), QStringLiteral("tab-of:Spotify (Brave)"));
        {
            MediaController later(nullptr, new FakeBackend(nullptr));
            QCOMPARE(later.preferredPlayer(), QStringLiteral("tab-of:Spotify (Brave)"));
        }
        // An id saved by an earlier version names nothing: automatic.
        QSettings().setValue(QStringLiteral("media/preferred"), QStringLiteral("neco-tab:brave/55d0c0de/7"));
        MediaController old(nullptr, new FakeBackend(nullptr));
        QCOMPARE(old.preferredPlayer(), QString());

        // Forgetting takes the tabs away at once.
        bridge.forgetBrowsers();
        QCOMPARE(media.players().size(), 0);
        media.setPreferredPlayer({});
    }

    void sourceGoneDuringVolumeChange()
    {
        struct Gone : FakeBackend {
            using FakeBackend::FakeBackend;
            void setVolume(const QString &id, double) override { emit playerRemoved(id); }
        };
        auto *backend = new Gone(nullptr);
        MediaController media(nullptr, backend);
        backend->play("spotify", "Song", "Artist");
        PlayerFlags flags;
        flags.canVolume = true;
        emit backend->flagsChanged("spotify", flags);
        media.setAppVolume(0.5);
        QVERIFY(media.players().isEmpty());
    }

    void rapidLikesKeepTheLastClick()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        backend->play("spotify", "Rapid", "Artist");
        PlayerFlags flags;
        flags.liked = 0;
        emit backend->flagsChanged("spotify", flags);
        media.toggleLike();
        media.toggleLike();
        flags.liked = 1;
        emit backend->flagsChanged("spotify", flags);
        QVERIFY(!media.liked());
        flags.liked = 0;
        emit backend->flagsChanged("spotify", flags);
        QVERIFY(!media.liked());
    }

    void heldSongDoesNotLikeTheVideo()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        const QString id = "neco-tab:brave/1/2";
        backend->play(id, "Held", "Artist");
        TrackInfo clip;
        clip.title = "Video";
        clip.url = "https://www.youtube.com/watch";
        emit backend->trackChanged(id, clip);
        PlayerFlags flags;
        flags.liked = 0;
        emit backend->flagsChanged(id, flags);
        QCOMPARE(media.title(), "Held");
        QVERIFY(!media.likesInApp());
        media.toggleLike();
        QCOMPARE(backend->likes, 0);
        QVERIFY(media.liked());
        media.toggleLike();
    }

    void demoStopsAndRestartsTheClock()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        backend->play("spotify", "Song", "Artist");
        media.setDemoMode(true);
        const int before = backend->reports;
        QTest::qWait(1200);
        QCOMPARE(backend->reports, before);
        emit backend->statusChanged("spotify", "Paused");
        emit backend->statusChanged("spotify", "Playing");
        media.setDemoMode(false);
        QTRY_VERIFY(backend->reports > before);
    }

    // The ♥ is shown right away; a site that doesn't take it is believed a moment later.
    void refusedLikeIsTakenBack()
    {
        MediaController media(nullptr, new FakeBackend(nullptr));
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge);
        const QJsonObject state = tab(QStringLiteral("Song"), QStringLiteral("Artist"), false, QStringLiteral("None"), false, 7,
                                      QStringLiteral("spotify"), false);
        c.send(state);
        QTRY_VERIFY(media.likesInApp());
        media.toggleLike();
        QVERIFY(media.liked());
        QTest::qWait(1700);
        c.send(state); // unchanged: the site said no
        QTRY_VERIFY(!media.liked());
        const int before = media.likedSongs().size();
        // The same the other way: the saved song stays saved.
        QJsonObject liked = state;
        liked.insert(QStringLiteral("liked"), true);
        media.toggleLike();
        c.send(liked);
        QTRY_COMPARE(media.likedSongs().size(), before + 1);
        media.toggleLike();
        QVERIFY(!media.liked());
        QTest::qWait(1700);
        c.send(liked);
        QTRY_VERIFY(media.liked());
        QCOMPARE(media.likedSongs().size(), before + 1);
        // Skipped before the site could tell: taken as done.
        media.toggleLike();
        c.send(tab(QStringLiteral("Next song"), QStringLiteral("Artist"), false, QStringLiteral("None"), false));
        QTRY_COMPARE(media.title(), QStringLiteral("Next song"));
        QCOMPARE(media.likedSongs().size(), before);
        media.toggleLike(); // the old and the new song both reported false
        c.send(tab("Third song", "Artist", false, "None", false));
        QTRY_COMPARE(media.title(), "Third song");
        QVERIFY(!media.liked());
        QCOMPARE(media.likedSongs().size(), before + 1);
        media.removeLiked(media.likedSongs().first().toMap().value("index").toInt());
    }

    // A paused tab in one browser doesn't hide the same song playing in another.
    void tabsStandOnlyForTheirBrowser()
    {
        auto *backend = new FakeBackend(nullptr);
        MediaController media(nullptr, backend);
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge); // as "Brave"
        c.send(tab(QStringLiteral("Song"), QStringLiteral("Artist"), false, QStringLiteral("None"), false, 7, QStringLiteral("spotify"), false));
        QTRY_VERIFY(media.available());
        const QString firefox = QStringLiteral("org.mpris.MediaPlayer2.firefox.instance_1_9");
        backend->play(firefox, QStringLiteral("Song"), QStringLiteral("Artist"));
        QCOMPARE(media.activePlayer(), firefox);

        const auto same = [](const char *app, const char *tab) { return SourceFilter::sameBrowser(QLatin1String(app), QLatin1String(tab)); };
        QVERIFY(same("brave", "brave"));
        QVERIFY(same("chromium", "vivaldi")); // only the engine's name on the system's side
        QVERIFY(same("vivaldi", "chrome"));   // passes for Chrome on the extension's
        QVERIFY(same("firefox", "librewolf"));
        QVERIFY(!same("brave", "chrome"));
        QVERIFY(!same("chrome", "brave"));
        QVERIFY(!same("firefox", "chromium"));
        QVERIFY(!same("chromium", "firefox"));
    }

    // A YouTube video isn't music on its own, but picking its tab by hand means wanting it.
    void aPickedVideoTabIsShown()
    {
        MediaController media(nullptr, new FakeBackend(nullptr));
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge);
        QJsonObject video = tab(QStringLiteral("A video"), QStringLiteral("Someone"), false, QStringLiteral("None"), false, 7, QStringLiteral("youtube"));
        video.insert(QStringLiteral("url"), QStringLiteral("https://www.youtube.com/watch?v=1"));
        video.insert(QStringLiteral("rate"), 2);
        c.send(video);
        QTRY_COMPARE(media.players().size(), 1);
        QVERIFY(!media.available());
        media.setPreferredPlayer(media.players().constFirst());
        QCOMPARE(media.title(), QStringLiteral("A video"));
        video.insert(QStringLiteral("title"), QStringLiteral("Another video"));
        c.send(video);
        QTRY_COMPARE(media.title(), QStringLiteral("Another video"));
        // At double speed the clock runs double.
        const qint64 start = media.position();
        QTest::qWait(400);
        QVERIFY(media.position() - start >= 780);
        // The site stops telling its volume: the slider is the app's again, and says so.
        QSignalSpy volume(&media, &MediaController::appVolumeChanged);
        video.remove(QStringLiteral("volume"));
        c.send(video);
        QTRY_VERIFY(!volume.isEmpty());
        QVERIFY(media.appVolume() != 0.4);
        media.setPreferredPlayer({});
        QVERIFY(!media.available());
    }

    void hostileTabsStayWithinLimits()
    {
        MediaController media(nullptr, new FakeBackend(nullptr));
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        media.setBridge(&bridge);
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#endif
        Client c(QStringLiteral("chrome-extension://abc"));
        pair(c, bridge);
        QJsonObject huge = tab(QStringLiteral("Song"), QStringLiteral("Artist"), false, QStringLiteral("None"), false);
        huge.insert(QStringLiteral("position"), 1e308);
        huge.insert(QStringLiteral("length"), 1e308);
        c.send(huge);
        QTRY_COMPARE(media.players().size(), 1);
        QVERIFY(media.length() > 0 && media.length() <= qint64(1e10));
        for (int i = 0; i < 100; ++i)
            c.send(tab(QStringLiteral("Song %1").arg(i), QStringLiteral("A"), false, QStringLiteral("None"), false, 100 + i));
        QTRY_COMPARE(media.players().size(), 32);
        QTest::qWait(200);
        QCOMPARE(media.players().size(), 32);
    }

    void extensionCopyFollowsTheBundledOne()
    {
        QTemporaryDir dir;
        const QString from = dir.filePath(QStringLiteral("from")), to = dir.filePath(QStringLiteral("data/extension"));
        auto write = [](const QString &path, const QByteArray &data) {
            QDir().mkpath(QFileInfo(path).path());
            QFile f(path);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write(data);
        };
        auto read = [](const QString &path) {
            QFile f(path);
            return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
        };
        QCOMPARE(BrowserBridge::syncExtension(from, to), QString());
        write(from + QStringLiteral("/manifest.json"), "{\"version\":\"1\"}");
        write(from + QStringLiteral("/content/a.js"), "a");
        write(dir.filePath(QStringLiteral("data/liked.json")), "mine");
        write(dir.filePath(QStringLiteral("data/extension.new-abc123/half")), "left by a crash");
        QCOMPARE(BrowserBridge::syncExtension(from, to), to);
        QCOMPARE(read(to + QStringLiteral("/content/a.js")), QByteArray("a"));
        write(from + QStringLiteral("/content/a.js"), "b"); // same version, new content
        QCOMPARE(BrowserBridge::syncExtension(from, to), to);
        QCOMPARE(read(to + QStringLiteral("/content/a.js")), QByteArray("b"));
        QCOMPARE(read(dir.filePath(QStringLiteral("data/liked.json"))), QByteArray("mine"));
        QCOMPARE(QDir(dir.filePath(QStringLiteral("data"))).entryList(QDir::AllEntries | QDir::NoDotAndDotDot, QDir::Name),
                 (QStringList{QStringLiteral("extension"), QStringLiteral("liked.json")}));
#ifdef Q_OS_UNIX
        // A link to someone's own folder: that folder is theirs.
        const QString link = dir.filePath(QStringLiteral("data/linked")), own = dir.filePath(QStringLiteral("own"));
        write(own + QStringLiteral("/manifest.json"), "{\"version\":\"mine\"}");
        QVERIFY(QFile::link(own, link));
        QCOMPARE(BrowserBridge::syncExtension(from, link), link);
        QCOMPARE(read(own + QStringLiteral("/manifest.json")), QByteArray("{\"version\":\"mine\"}"));
        QVERIFY(QFileInfo(link).isSymLink());
#endif
    }

    void volumeDragAsksOncePerTab()
    {
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        Client c("chrome-extension://abc");
        pair(c, bridge);
        TrackInfo a, b;
        a.title = "One";
        b.title = "Two";
        c.send(tab(a.title, "Band", false, "None", false));
        c.send(tab(b.title, "Band", false, "None", false, 8));
        QTRY_VERIFY(bridge.match(a) && bridge.match(b));
        const auto first = bridge.match(a)->key, second = bridge.match(b)->key;
        for (int i = 1; i <= 10; ++i)
            bridge.command(first, "volume", i / 10.0);
        bridge.command(second, "mute", true);
        QTest::qWait(1900);
        QStringList reports;
        for (const auto &msg : std::as_const(c.received)) {
            if (msg["action"] == "report")
                reports << msg["tab"].toString();
        }
        reports.sort();
        QCOMPARE(reports, (QStringList{"7", "8"}));
    }

    void themeOnlyWhenWanted()
    {
        SkinManager skins(nullptr);
        MediaController media(nullptr, new FakeBackend(nullptr));
        BrowserBridge bridge(nullptr, 0);
        bridge.followTheme(skins, media);
        bridge.activate();
        QSignalSpy requests(&bridge, &BrowserBridge::themeRequested);
        skins.setActiveSkinId("builtin:teletext");
        emit media.paletteChanged();
        QVERIFY(requests.isEmpty());
        bridge.setThemeSites(false);
        Client c("chrome-extension://abc");
        pair(c, bridge);
        QVERIFY(!c.take("theme")["on"].toBool());
        emit media.paletteChanged();
        QVERIFY(requests.isEmpty());
        bridge.setThemeSites(true);
        const auto theme = c.take("theme")["theme"].toObject();
        QCOMPARE(theme["font"].toString(), QStringLiteral("Bedstead"));
        const QString id = skins.duplicateSkin("builtin:teletext");
        QVERIFY(!id.isEmpty());
        skins.setActiveSkinId(id);
        const auto copy = c.take("theme")["theme"].toObject();
        QVERIFY(!copy.isEmpty());
        // Until the folder watcher tells us, a palette change uses the copy already read.
        QVERIFY(QFile::remove(skins.skinsFolder() + "/" + id + ".neco"));
        emit media.paletteChanged();
        QCOMPARE(bridge.theme(), copy);
        skins.setActiveSkinId("builtin:controls");
        QVERIFY(c.take("theme")["theme"].toObject() != theme);
    }

    void themeFromPlayer()
    {
        QFile f(QStringLiteral(":/skins/teletext.neco"));
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QJsonObject theme = BrowserBridge::themeFromSkin(QJsonDocument::fromJson(f.readAll()).object());
        QVERIFY(theme.value(QStringLiteral("dark")).toBool());
        for (const char *key : {"base", "bg", "surface", "highlight", "text", "subtext", "accent", "accentText"})
            QVERIFY2(QColor(theme.value(QLatin1String(key)).toString()).isValid(), key);
        QCOMPARE(theme.value(QStringLiteral("font")).toString(), QStringLiteral("Bedstead"));
        QVERIFY(theme.value(QStringLiteral("fontData")).toString().size() > 1000);
        // A font imported into the player has no name for a site: its colors still go.
        f.seek(0);
        const QByteArray imported = f.readAll().replace("\"Bedstead\"", "\"asset:Bedstead.otf\"");
        const QJsonObject t1 = BrowserBridge::themeFromSkin(QJsonDocument::fromJson(imported).object());
        QVERIFY(!t1.contains(QStringLiteral("font")));
        QCOMPARE(t1.value(QStringLiteral("bg")), theme.value(QStringLiteral("bg")));
        // A light player: dark text, readable.
        QFile light(QStringLiteral(":/skins/controls.neco"));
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
