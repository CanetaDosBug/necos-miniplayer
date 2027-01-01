#pragma once

#include "mediabackend.h"
#include "sourcefilter.h"

#include <QColor>
#include <QElapsedTimer>
#include <QHash>
#include <QImage>
#include <QObject>
#include <QPointF>
#include <QPointer>
#include <QStringList>
#include <QTimer>
#include <QUrl>
#include <QtQml/qqmlregistration.h>
#include <optional>

class QJSEngine;
class QNetworkAccessManager;
class QNetworkReply;
class QQmlEngine;
class AppVolume;
class BrowserBridge;
class LikedSongs;
class SystemVolume;

// "What is playing" + media controls + album-art palette + system volume.
// Platform specifics live in MediaBackend implementations (MPRIS on Linux, SMTC on Windows).
class MediaController : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Media)
    QML_SINGLETON

    // Something allowed by the source filter is playing or paused.
    Q_PROPERTY(bool available READ available NOTIFY activePlayerChanged)
    Q_PROPERTY(QStringList players READ players NOTIFY playersChanged)
    Q_PROPERTY(QStringList playerNames READ playerNames NOTIFY playersChanged)
    Q_PROPERTY(QString activePlayer READ activePlayer NOTIFY activePlayerChanged)
    Q_PROPERTY(QString playerName READ playerName NOTIFY activePlayerChanged)
    Q_PROPERTY(QString preferredPlayer READ preferredPlayer WRITE setPreferredPlayer NOTIFY preferredPlayerChanged)
    // App behind the music ("spotify", "brave"…): lets players adapt to it.
    Q_PROPERTY(QString sourceApp READ sourceApp NOTIFY activePlayerChanged)
    // Source filter: which apps (and which media inside browsers) the player shows.
    Q_PROPERTY(bool filterSources READ filterSources WRITE setFilterSources NOTIFY sourcesChanged)
    Q_PROPERTY(QVariantList sources READ sources NOTIFY sourcesChanged)

    Q_PROPERTY(QString title READ title NOTIFY metadataChanged)
    Q_PROPERTY(QString artist READ artist NOTIFY metadataChanged)
    Q_PROPERTY(QString album READ album NOTIFY metadataChanged)
    Q_PROPERTY(QString artUrl READ artUrl NOTIFY metadataChanged)
    Q_PROPERTY(qint64 length READ length NOTIFY metadataChanged)
    Q_PROPERTY(qint64 position READ position NOTIFY positionChanged)

    Q_PROPERTY(bool playing READ playing NOTIFY statusChanged)
    Q_PROPERTY(bool shuffle READ shuffle NOTIFY statusChanged)
    Q_PROPERTY(QString loopStatus READ loopStatus NOTIFY statusChanged)
    Q_PROPERTY(double volume READ volume NOTIFY statusChanged)
    Q_PROPERTY(bool canSeek READ canSeek NOTIFY statusChanged)
    // Shuffle and repeat reach the music app (browsers only take them through the extension).
    Q_PROPERTY(bool canShuffle READ canShuffle NOTIFY statusChanged)
    Q_PROPERTY(bool canLoop READ canLoop NOTIFY statusChanged)
    // The music plays in a browser that the extension doesn't reach (yet): it would add shuffle,
    // repeat, the site's own ♥ and one player per tab.
    Q_PROPERTY(bool needsExtension READ needsExtension NOTIFY statusChanged)
    // How fast the song plays (1 = normal): the lyrics time their next change with it.
    Q_PROPERTY(double rate READ rate NOTIFY statusChanged)

    // Palette extracted from the album art (for skins with automatic colors).
    Q_PROPERTY(QColor coverColor READ coverColor NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverColor2 READ coverColor2 NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverDark READ coverDark NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverLight READ coverLight NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverText READ coverText NOTIFY paletteChanged)
    // How dark its darkest parts are and how light its lightest (0..1): what a print calls black and white.
    Q_PROPERTY(QPointF coverTones READ coverTones NOTIFY paletteChanged)

    Q_PROPERTY(double systemVolume READ systemVolume NOTIFY systemVolumeChanged)
    Q_PROPERTY(bool systemMuted READ systemMuted NOTIFY systemVolumeChanged)
    Q_PROPERTY(bool watchSystemVolume READ watchSystemVolume WRITE setWatchSystemVolume NOTIFY watchSystemVolumeChanged)
    // Volume of just the music app (e.g. Spotify), when its audio stream can be found.
    Q_PROPERTY(bool appVolumeAvailable READ appVolumeAvailable NOTIFY appVolumeChanged)
    Q_PROPERTY(double appVolume READ appVolume NOTIFY appVolumeChanged)
    Q_PROPERTY(bool appMuted READ appMuted NOTIFY appVolumeChanged)

    // ♥: the current song is in your liked songs; the whole list.
    Q_PROPERTY(bool liked READ liked NOTIFY likedChanged)
    // The ♥ also likes the song in the music site's own account (a browser tab, through the
    // extension).
    Q_PROPERTY(bool likesInApp READ likesInApp NOTIFY likedChanged)
    // Sleep timer: minutes left before the music pauses by itself (0 = off).
    Q_PROPERTY(int sleepMinutes READ sleepMinutes NOTIFY sleepChanged)
    Q_PROPERTY(QVariantList likedSongs READ likedSongs NOTIFY likedChanged)

    // Pretends nothing is playing (screenshots/demos without showing what you listen to).
    Q_PROPERTY(bool demoMode READ demoMode WRITE setDemoMode NOTIFY demoModeChanged)

public:
    // No default argument for `parent` on purpose: a default-constructible singleton would make
    // QML create a second instance instead of calling create().
    explicit MediaController(QObject *parent, MediaBackend *backend = nullptr);
    ~MediaController() override;
    static MediaController *instance() { return s_instance; }
    static MediaController *create(QQmlEngine *, QJSEngine *);

    bool available() const { return !m_demoMode && !m_active.isEmpty(); }
    QStringList players() const;
    QStringList playerNames() const;
    QString activePlayer() const { return m_demoMode ? QString() : m_active; }
    QString playerName() const;
    // The player picked by hand. A browser tab's id dies with its connection: what is kept for
    // next time is its browser and site ("Spotify (Brave)"), and this follows the tab that has them.
    QString preferredPlayer() const;
    void setPreferredPlayer(const QString &id);
    QString sourceApp() const { return m_demoMode || m_active.isEmpty() ? QString() : SourceFilter::appKey(m_active); }
    bool filterSources() const { return m_filterSources; }
    void setFilterSources(bool on);
    QVariantList sources() const;
    Q_INVOKABLE void setSourceRule(const QString &appKey, const QString &rule);
    // Would this player be shown (filter rules applied to what it plays now)?
    bool allowed(const QString &id) const;

    QString title() const;
    QString artist() const;
    QString album() const;
    QString artUrl() const;
    qint64 length() const;
    qint64 position() const;
    bool playing() const;
    bool shuffle() const;
    QString loopStatus() const;
    double volume() const;
    bool canSeek() const;
    double rate() const;
    bool canShuffle() const;
    bool canLoop() const;
    bool needsExtension() const;
    bool likesInApp() const;
    // Another source of players next to the system's (MPRIS / SMTC).
    void addBackend(MediaBackend *backend);
    // The extension's browser tabs become players of their own; the browser's system player
    // steps aside while it plays the same song as one of them.
    void setBridge(BrowserBridge *bridge);

    QColor coverColor() const { return m_palette.main; }
    QColor coverColor2() const { return m_palette.second; }
    QColor coverDark() const { return m_palette.dark; }
    QColor coverLight() const { return m_palette.light; }
    QColor coverText() const { return m_palette.text; }
    QPointF coverTones() const { return m_palette.tones; }

    double systemVolume() const;
    bool systemMuted() const;
    bool watchSystemVolume() const { return m_watchVolume; }
    void setWatchSystemVolume(bool on);
    bool appVolumeAvailable() const;
    double appVolume() const;
    bool appMuted() const;
    bool liked() const;
    QVariantList likedSongs() const;

    bool demoMode() const { return m_demoMode; }
    void setDemoMode(bool on);

    Q_INVOKABLE void playPause();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();
    Q_INVOKABLE void seek(qint64 ms);
    Q_INVOKABLE void seekBy(qint64 deltaMs);
    Q_INVOKABLE void toggleShuffle();
    Q_INVOKABLE void cycleLoop();
    Q_INVOKABLE void setVolume(double v);
    Q_INVOKABLE void raise();
    int sleepMinutes() const;
    Q_INVOKABLE void setSleepTimer(int minutes); // 0 turns it off
    Q_INVOKABLE void cycleSleepTimer();          // off → 15 → 30 → 60 → 90 → off
    // The song on the player, as "Title — Artist" (to copy, or to look it up somewhere).
    Q_INVOKABLE QString songText() const;
    Q_INVOKABLE void searchSong(const QString &site) const; // "spotify", "ytmusic", "youtube"

    Q_INVOKABLE void setSystemVolume(double v);
    Q_INVOKABLE void changeSystemVolume(double delta);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void refreshSystemVolume();
    Q_INVOKABLE void setAppVolume(double v);
    Q_INVOKABLE void changeAppVolume(double delta);
    Q_INVOKABLE void toggleAppMute();
    Q_INVOKABLE void toggleLike();
    Q_INVOKABLE void removeLiked(int index);
    Q_INVOKABLE QString exportLiked(const QUrl &file) const;

    struct Palette {
        QColor main, second, dark, light, text;
        QPointF tones{0, 1};
    };
    static Palette defaultPalette();
    static Palette paletteFromImage(const QImage &image);
    // The colors a cover gives a player (main, second, dark, light, text, and its tones), for the sample songs:
    // a file or a picture of the app's. No picture = the colors of a song without a cover.
    Q_INVOKABLE static QVariantMap colorsOf(const QUrl &picture);

signals:
    void playersChanged();
    void activePlayerChanged();
    void preferredPlayerChanged();
    void metadataChanged();
    void positionChanged();
    // The position jumped (a seek, a new song): what follows it closely (lyrics) jumps too.
    void positionJumped();
    void statusChanged();
    void paletteChanged();
    void systemVolumeChanged();
    void watchSystemVolumeChanged();
    void demoModeChanged();
    void sourcesChanged();
    void appVolumeChanged();
    void likedChanged();
    void likeSaveFailed(const QString &message);
    void sleepChanged();

private:
    struct Player {
        QString identity;
        QString status; // Playing / Paused / Stopped
        TrackInfo track;
        PlayerFlags flags;
        qint64 positionMs = 0;
        QElapsedTimer positionClock;
        // What the player reported is a little off from the local clock: the difference fades out
        // over a moment instead of making the position jump (never backwards).
        double skewMs = 0;
        qint64 skewDurMs = 0;
        // Where it is now: the last known position, the time since, and what is left of the skew.
        qint64 extrapolated() const;
        // Folds the current position into positionMs (before the clock or rate changes).
        void settle();
        qint64 lastPlayingAt = 0;
        // A browser has one set of media controls for all its tabs: when it moves from your song
        // to a video the filter skips, the player keeps showing the song (paused) instead of
        // vanishing, until the browser plays music again.
        TrackInfo held;
        qint64 heldPositionMs = 0;
        bool holding = false;
        const TrackInfo &shownTrack() const { return holding ? held : track; }
        // A ♥ pressed on the site, not confirmed by it yet: the list here waits for its answer.
        struct Like { TrackInfo track; bool on = false; QElapsedTimer since; };
        std::optional<Like> asked;
        QString shownStatus() const { return holding ? QStringLiteral("Paused") : status; }
    };

    const Player *cur() const;
    bool remember(const QString &id, const QString &name);
    bool passes(const QString &id, const TrackInfo &track) const;
    void keepLike(Player &player);
    void releaseHolds();
    void connectBackend(MediaBackend *backend);
    MediaBackend *backendFor(const QString &id) const { return m_owner.value(id); }
    void chooseActive();
    void updatePalette();
    void computePaletteAsync(const QString &url, const QByteArray &data, const QString &path);
    void setPalette(const Palette &p);

    static MediaController *s_instance;

    void retargetAppVolume();

    QList<QPointer<MediaBackend>> m_backends;
    QHash<QString, QPointer<MediaBackend>> m_owner; // player id → the backend that reported it
    SystemVolume *m_systemVolume = nullptr;
    AppVolume *m_appVolume = nullptr;
    LikedSongs *m_liked = nullptr;
    BrowserBridge *m_bridge = nullptr;
    SourceFilter m_filter;
    bool m_filterSources = true;
    QHash<QString, Player> m_players;
    qint64 m_playOrder = 0; // counts up with every start: who played last
    QString m_active;
    QString m_preferred;
    QString m_preferredTab;   // the browser and site of a picked tab
    QString m_shownPreferred; // what preferredPlayer() last said
    QTimer m_tick;
    QTimer m_poll;
    QTimer m_sleep;       // fires when the sleep timer is up
    QTimer m_sleepMinute; // updates the minutes left
    QElapsedTimer m_sleepClock;
    int m_sleepTotal = 0;
    QTimer m_volumePoll;
    bool m_watchVolume = false;
    bool m_demoMode = false;

    Palette m_palette;
    QString m_paletteUrl;
    QNetworkAccessManager *m_nam = nullptr;
    QPointer<QNetworkReply> m_artReply;
};
