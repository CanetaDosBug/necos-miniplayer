#pragma once

#include "mediabackend.h"

#include <QElapsedTimer>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QTimer>
#include <QtQml/qqmlregistration.h>
#include <optional>

class MediaController;
class SkinManager;
class QJSEngine;
class QQmlEngine;
class QWebSocket;
class QWebSocketServer;

// The bridge to the browser extension: a WebSocket on 127.0.0.1 that only browser extensions
// reach. Browsers tell the system (MPRIS, SMTC) what plays, but not shuffle, repeat or the ♥:
// the extension, inside the music site's tab, reads those from the page and presses the page's
// own buttons, with the account the person is already signed in with. It also paints the site
// with the colors of the player.
//
// Only extensions get in (the Origin is checked: a web page can't pretend to be one), and only
// after pairing once with a code shown in Settings: then they present a token kept by both.
class BrowserBridge : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Bridge)
    QML_SINGLETON

    // Built with Qt WebSockets (else the extension can't connect at all).
    Q_PROPERTY(bool available READ available CONSTANT)
    Q_PROPERTY(bool listening READ listening NOTIFY listeningChanged)
    // Another program holds the port.
    Q_PROPERTY(bool portBusy READ portBusy NOTIFY listeningChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(int port READ port CONSTANT)
    // Paired browsers connected right now ("Brave", "Firefox"…).
    Q_PROPERTY(QStringList browsers READ browsers NOTIFY browsersChanged)
    Q_PROPERTY(bool connected READ connected NOTIFY browsersChanged)
    Q_PROPERTY(int pairedCount READ pairedCount NOTIFY pairedChanged)
    // The code an extension types once to pair (changes after use, and every 10 minutes).
    Q_PROPERTY(QString pairingCode READ pairingCode NOTIFY pairingCodeChanged)
    // Paint the music sites with the player's colors.
    Q_PROPERTY(bool themeSites READ themeSites WRITE setThemeSites NOTIFY themeSitesChanged)
    // Where the extension's files are (to load it unpacked), "" when not found.
    Q_PROPERTY(QString extensionFolder READ extensionFolder CONSTANT)

public:
    static constexpr quint16 kDefaultPort = 47811;

    // What a tab says about what it plays (unknown flags are empty). Each tab is a player of
    // its own for the app ("Spotify (Brave)"), with the id "neco-tab:<browser>/<socket>/<tab>".
    struct Tab {
        QString key; // the player id
        QWebSocket *socket = nullptr;
        QString tabId;
        QString site; // "spotify", "ytmusic"…
        QString title, artist, album, art, url;
        bool playing = false;
        qint64 positionMs = -1, lengthMs = 0;
        bool canSeek = false;
        qint64 updatedAt = 0;
        std::optional<bool> shuffle;
        QString repeat; // None / Playlist / Track, "" = the site has no repeat
        std::optional<bool> liked;
        double volume = -1; // the site's own, 0…1 (-1 = it doesn't tell)
        bool muted = false;
        double rate = 1; // playback speed
        qint64 resyncAt = 0; // a command is settling: after this, the tab's flags are told again
    };

    // No default argument for `parent` on purpose (see MediaController).
    // `port`: -1 = the one in the settings (47811 unless changed), 0 = any free one (tests).
    explicit BrowserBridge(QObject *parent, int port = -1);
    ~BrowserBridge() override;
    static BrowserBridge *instance() { return s_instance; }
    static BrowserBridge *create(QQmlEngine *, QJSEngine *);

    static bool available();
    bool listening() const;
    bool portBusy() const { return m_portBusy; }
    bool enabled() const { return m_enabled; }
    void setEnabled(bool on);
    int port() const { return m_port; }
    QStringList browsers() const;
    bool connected() const { return !browsers().isEmpty(); }
    int pairedCount() const;
    QString pairingCode() const { return m_code; }
    bool themeSites() const { return m_themeSites; }
    void setThemeSites(bool on);
    QString extensionFolder() const;

    // Starts listening (when on). Pictures of the app (--render, --snapshot) never do.
    void activate();

    // A new code, asked for by the person: also ends the wait after wrong guesses.
    Q_INVOKABLE void newPairingCode();
    // Puts the code on the clipboard, to paste in the extension's window.
    Q_INVOKABLE void copyPairingCode() const;
    Q_INVOKABLE void forgetBrowsers();
    Q_INVOKABLE void openExtensionFolder() const;

    // The tab playing this song (matched by title, and artist when both tell), or nullptr.
    // `app`: only tabs of this browser (SourceFilter::appKey of its system player).
    const Tab *match(const TrackInfo &track, const QString &app = {}) const;
    // playpause, next, previous, seek (ms), shuffle (on/off), repeat (None/Playlist/Track),
    // like (true/false), report (send the state now), raise (show the tab).
    void command(const QString &playerId, const QString &action, const QVariant &value = {});
    // The tabs as players, for MediaController.
    MediaBackend *backend() const;
    // "Brave" → "brave", "Microsoft Edge" → "msedge": the same keys as the system's players.
    static QString browserKey(const QString &browserName);
    // Makes `to` the same as the extension folder `from` (swapped in whole, never half copied).
    // Returns `to`, or "" when there is no extension there.
    static QString syncExtension(const QString &from, const QString &to);
    // The player's look for the sites ({} = nothing to paint).
    void followTheme(SkinManager &skins, MediaController &media);
    QJsonObject theme() const { return m_theme; }
    // Colors, corners and font of a player (.neco JSON), for the sites. `autoColors` resolves
    // "auto:main" and friends (the album colors): {main, second, dark, light, text}.
    static QJsonObject themeFromSkin(const QJsonObject &skin, const QHash<QString, QString> &autoColors = {});

signals:
    void listeningChanged();
    void enabledChanged();
    void browsersChanged();
    void pairedChanged();
    void pairingCodeChanged();
    void themeSitesChanged();
    // A tab's song or flags changed, or a tab went away.
    void tabsChanged();
    void themeRequested();

private:
    struct Client {
        QPointer<QWebSocket> socket;
        QString browser;
        bool paired = false;
        bool spoke = false; // said hello, or tried to pair
        quint64 order = 0;  // who connected first
        QString token;      // hash of the token it paired with
        QString key;        // the hash it says it has, until it proves it…
        QString nonces;     // …by signing these
    };

    void start();
    void stop();
    bool m_active = false;
    bool m_portBusy = false;
    void onConnection();
    void onMessage(QWebSocket *socket, const QString &text);
    void onGone(QWebSocket *socket);
    void dropClient(QWebSocket *socket);
    void removeTabs(QWebSocket *socket);
    void replaceTwins(QWebSocket *socket, const QString &token);
    void rollCode();
    void send(QWebSocket *socket, const QJsonObject &msg) const;
    void sendTheme(QWebSocket *socket) const;
    void welcome(QWebSocket *socket, const QJsonObject &hello);
    void letIn(QWebSocket *socket, const QString &tokenHash);
    QString issueToken(const QString &browser);
    void updateTab(QWebSocket *socket, const QJsonObject &msg);
    void removeTab(const QString &key);
    QString tabKey(QWebSocket *socket, const QString &tabId) const;

    static BrowserBridge *s_instance;
    QWebSocketServer *m_server = nullptr;
    quint16 m_port = kDefaultPort;
    bool m_enabled = true;
    bool m_themeSites = true;
    QHash<QWebSocket *, Client> m_clients;
    QHash<QString, Tab> m_tabs;
    class TabBackend;
    TabBackend *m_backend = nullptr;
    QString m_code;
    QTimer m_codeTimer;
    // Wrong codes from every connection together: reconnecting doesn't start over.
    int m_failedGuesses = 0;
    QElapsedTimer m_clock;
    QElapsedTimer m_lockClock;
    qint64 m_lockMs = 0;
    quint64 m_connections = 0;
    QHash<QString, QTimer *> m_reports;
    QJsonObject m_themeSkin;
    QJsonObject m_theme;
};
