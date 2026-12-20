#pragma once

#include <QObject>
#include <QString>

// What a platform media integration reports about one player (MPRIS on Linux, SMTC on Windows).
struct TrackInfo {
    QString title;
    QString artist;
    QString album;
    QString artUrl;  // file:// or https:// image
    QString trackId; // opaque id used for seeking (MPRIS)
    QString url;     // page or file being played, when the player tells (xesam:url)
    qint64 lengthMs = 0;
};

struct PlayerFlags {
    bool shuffle = false;
    QString loop = QStringLiteral("None"); // None / Playlist / Track
    double volume = 1.0;
    bool canSeek = false;
    double rate = 1.0;
    // The player takes shuffle / repeat from other programs (browsers don't: see BrowserBridge).
    bool canShuffle = false;
    bool canLoop = false;
    // The ♥ of the music site itself (browser tabs, through the extension): -1 = the player has
    // none (the app keeps its own list), 0 / 1 = not liked / liked in your account there.
    int liked = -1;
    // The player's own volume can be set (a site's volume, through the extension): the player
    // controls it instead of the whole app's sound stream.
    bool canVolume = false;
    bool muted = false;
};

// Platform backend. All signals are emitted on the GUI thread.
class MediaBackend : public QObject
{
    Q_OBJECT
public:
    explicit MediaBackend(QObject *parent) : QObject(parent) {}

    virtual void playPause(const QString &id) = 0;
    virtual void next(const QString &id) = 0;
    virtual void previous(const QString &id) = 0;
    // `currentMs` lets backends without absolute seeking fall back to a relative seek.
    virtual void seek(const QString &id, qint64 ms, qint64 currentMs, const QString &trackId) = 0;
    virtual void setShuffle(const QString &id, bool on) = 0;
    virtual void setLoop(const QString &id, const QString &mode) = 0;
    virtual void setVolume(const QString &id, double volume) = 0;
    // Likes (or unlikes) the song in the player's own account (players with flags.liked >= 0).
    virtual void setLiked(const QString &id, bool liked) { Q_UNUSED(id) Q_UNUSED(liked) }
    virtual void setMuted(const QString &id, bool muted) { Q_UNUSED(id) Q_UNUSED(muted) }
    virtual void raise(const QString &id) = 0;
    virtual void refreshPosition(const QString &id) = 0;
    // Process that owns the player (0 = unknown); helps find its audio stream for per-app volume.
    virtual qint64 processId(const QString &id) const { Q_UNUSED(id) return 0; }

signals:
    void playerAdded(const QString &id, const QString &identity);
    void playerRemoved(const QString &id);
    void identityChanged(const QString &id, const QString &identity);
    void trackChanged(const QString &id, const TrackInfo &track);
    void statusChanged(const QString &id, const QString &status); // Playing / Paused / Stopped
    // Where the player is: a seek or a new song (jumps there right away).
    void positionChanged(const QString &id, qint64 ms);
    // Where the player said it was when asked (refreshPosition), `ageMs` ago (half the round
    // trip): the extrapolated position eases toward it instead of jumping back and forth.
    void positionReported(const QString &id, qint64 ms, qint64 ageMs);
    void flagsChanged(const QString &id, const PlayerFlags &flags);
    void processIdChanged(const QString &id); // processId() learned (looked up in the background)
};

// Platform factory (nullptr when the platform has no media integration).
MediaBackend *createMediaBackend(QObject *parent);
