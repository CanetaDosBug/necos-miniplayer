#pragma once

#include "mediabackend.h"

#include <QColor>
#include <QElapsedTimer>
#include <QHash>
#include <QImage>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QNetworkAccessManager;
class QNetworkReply;
class QQmlEngine;
class SystemVolume;

// "What is playing" + media controls + album-art palette + system volume.
// Platform specifics live in MediaBackend implementations (MPRIS on Linux, SMTC on Windows).
class MediaController : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Media)
    QML_SINGLETON

    Q_PROPERTY(bool available READ available NOTIFY playersChanged)
    Q_PROPERTY(QStringList players READ players NOTIFY playersChanged)
    Q_PROPERTY(QStringList playerNames READ playerNames NOTIFY playersChanged)
    Q_PROPERTY(QString activePlayer READ activePlayer NOTIFY activePlayerChanged)
    Q_PROPERTY(QString playerName READ playerName NOTIFY activePlayerChanged)
    Q_PROPERTY(QString preferredPlayer READ preferredPlayer WRITE setPreferredPlayer NOTIFY preferredPlayerChanged)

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

    // Palette extracted from the album art (for skins with automatic colors).
    Q_PROPERTY(QColor coverColor READ coverColor NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverColor2 READ coverColor2 NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverDark READ coverDark NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverLight READ coverLight NOTIFY paletteChanged)
    Q_PROPERTY(QColor coverText READ coverText NOTIFY paletteChanged)

    Q_PROPERTY(double systemVolume READ systemVolume NOTIFY systemVolumeChanged)
    Q_PROPERTY(bool systemMuted READ systemMuted NOTIFY systemVolumeChanged)
    Q_PROPERTY(bool watchSystemVolume READ watchSystemVolume WRITE setWatchSystemVolume NOTIFY watchSystemVolumeChanged)

    // Pretends nothing is playing (screenshots/demos without showing what you listen to).
    Q_PROPERTY(bool demoMode READ demoMode WRITE setDemoMode NOTIFY demoModeChanged)

public:
    // No default argument for `parent` on purpose: a default-constructible singleton would make
    // QML create a second instance instead of calling create().
    explicit MediaController(QObject *parent, MediaBackend *backend = nullptr);
    ~MediaController() override;
    static MediaController *instance() { return s_instance; }
    static MediaController *create(QQmlEngine *, QJSEngine *);

    bool available() const { return !m_demoMode && !m_players.isEmpty(); }
    QStringList players() const;
    QStringList playerNames() const;
    QString activePlayer() const { return m_demoMode ? QString() : m_active; }
    QString playerName() const;
    QString preferredPlayer() const { return m_preferred; }
    void setPreferredPlayer(const QString &id);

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

    QColor coverColor() const { return m_palette.main; }
    QColor coverColor2() const { return m_palette.second; }
    QColor coverDark() const { return m_palette.dark; }
    QColor coverLight() const { return m_palette.light; }
    QColor coverText() const { return m_palette.text; }

    double systemVolume() const;
    bool systemMuted() const;
    bool watchSystemVolume() const { return m_watchVolume; }
    void setWatchSystemVolume(bool on);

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

    Q_INVOKABLE void setSystemVolume(double v);
    Q_INVOKABLE void changeSystemVolume(double delta) { setSystemVolume(systemVolume() + delta); }
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void refreshSystemVolume();

    struct Palette {
        QColor main, second, dark, light, text;
    };
    static Palette defaultPalette();
    static Palette paletteFromImage(const QImage &image);

signals:
    void playersChanged();
    void activePlayerChanged();
    void preferredPlayerChanged();
    void metadataChanged();
    void positionChanged();
    void statusChanged();
    void paletteChanged();
    void systemVolumeChanged();
    void watchSystemVolumeChanged();
    void demoModeChanged();

private:
    struct Player {
        QString identity;
        QString status; // Playing / Paused / Stopped
        TrackInfo track;
        PlayerFlags flags;
        qint64 positionMs = 0;
        QElapsedTimer positionClock;
        qint64 lastPlayingAt = 0;
    };

    const Player *cur() const;
    void connectBackend();
    void chooseActive();
    void updatePalette();
    void computePaletteAsync(const QString &url, const QByteArray &data, const QString &path);
    void setPalette(const Palette &p);

    static MediaController *s_instance;

    QPointer<MediaBackend> m_backend;
    SystemVolume *m_systemVolume = nullptr;
    QHash<QString, Player> m_players;
    QString m_active;
    QString m_preferred;
    QTimer m_tick;
    QTimer m_poll;
    QTimer m_volumePoll;
    bool m_watchVolume = false;
    bool m_demoMode = false;

    Palette m_palette;
    QString m_paletteUrl;
    QNetworkAccessManager *m_nam = nullptr;
    QPointer<QNetworkReply> m_artReply;
};
