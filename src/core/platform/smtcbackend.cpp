// Windows: System Media Transport Controls (the media flyout next to the volume control).
// Spotify, Chrome/Edge/Firefox (YouTube, YT Music, Spotify Web…), Windows Media Player, VLC 4,
// and every app that shows up there.
// C++/WinRT first, before Qt's keyword macros (emit, signals…) are defined.
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.Control.h>
#include <winrt/Windows.Media.h>
#include <winrt/Windows.Storage.Streams.h>

#include "mediabackend.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QHash>
#include <QPointer>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>

#include <chrono>
#include <memory>
#include <vector>

namespace wf = winrt::Windows::Foundation;
namespace wm = winrt::Windows::Media;
namespace wmc = winrt::Windows::Media::Control;
namespace wss = winrt::Windows::Storage::Streams;

namespace {
QString toQString(const winrt::hstring &s)
{
    return QString::fromWCharArray(s.c_str(), int(s.size()));
}

// "Spotify.exe" → "Spotify", "SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify" → "Spotify", "chrome" → "Chrome".
QString prettyName(const QString &aumid)
{
    static const QHash<QString, QString> known = {
        {QStringLiteral("chrome"), QStringLiteral("Chrome")},
        {QStringLiteral("msedge"), QStringLiteral("Edge")},
        {QStringLiteral("308046b0af4a39cb"), QStringLiteral("Firefox")},
        {QStringLiteral("firefox"), QStringLiteral("Firefox")},
        {QStringLiteral("brave"), QStringLiteral("Brave")},
        {QStringLiteral("opera"), QStringLiteral("Opera")},
        {QStringLiteral("vlc"), QStringLiteral("VLC")},
    };
    QString name = aumid.section(QLatin1Char('!'), -1);
    name = name.section(QLatin1Char('\\'), -1);
    if (name.endsWith(QLatin1String(".exe"), Qt::CaseInsensitive))
        name.chop(4);
    const auto it = known.constFind(name.toLower());
    if (it != known.constEnd())
        return it.value();
    if (!name.isEmpty())
        name[0] = name[0].toUpper();
    return name.isEmpty() ? QStringLiteral("Media") : name;
}

qint64 toMs(wf::TimeSpan span)
{
    return std::chrono::duration_cast<std::chrono::milliseconds>(span).count();
}

QString statusName(wmc::GlobalSystemMediaTransportControlsSessionPlaybackStatus s)
{
    using S = wmc::GlobalSystemMediaTransportControlsSessionPlaybackStatus;
    switch (s) {
    case S::Playing: return QStringLiteral("Playing");
    case S::Paused: return QStringLiteral("Paused");
    default: return QStringLiteral("Stopped");
    }
}

class SmtcBackend : public MediaBackend
{
    Q_OBJECT
public:
    explicit SmtcBackend(QObject *parent)
        : MediaBackend(parent)
    {
        m_artDir = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/necos-miniplayer/art");
        QDir().mkpath(m_artDir);
        QPointer<SmtcBackend> self(this);
        try {
            wmc::GlobalSystemMediaTransportControlsSessionManager::RequestAsync().Completed(
                [self](wf::IAsyncOperation<wmc::GlobalSystemMediaTransportControlsSessionManager> const &op, wf::AsyncStatus status) {
                    if (status != wf::AsyncStatus::Completed)
                        return;
                    auto manager = op.GetResults();
                    QMetaObject::invokeMethod(qApp, [self, manager] {
                        if (self)
                            self->setManager(manager);
                    }, Qt::QueuedConnection);
                });
        } catch (const winrt::hresult_error &) {
            // SMTC unavailable (very old Windows 10): the app still works, just without media info.
        }
    }

    ~SmtcBackend() override
    {
        m_sessionsToken.revoke();
        m_sessions.clear();
    }

    void playPause(const QString &id) override { withSession(id, [](auto &s) { s.TryTogglePlayPauseAsync(); }); }
    void next(const QString &id) override { withSession(id, [](auto &s) { s.TrySkipNextAsync(); }); }
    void previous(const QString &id) override { withSession(id, [](auto &s) { s.TrySkipPreviousAsync(); }); }
    void seek(const QString &id, qint64 ms, qint64, const QString &) override
    {
        // Ticks of 100 ns.
        withSession(id, [ms](auto &s) { s.TryChangePlaybackPositionAsync(ms * 10000); });
    }
    void setShuffle(const QString &id, bool on) override { withSession(id, [on](auto &s) { s.TryChangeShuffleActiveAsync(on); }); }
    void setLoop(const QString &id, const QString &mode) override
    {
        const auto m = mode == QLatin1String("Track") ? wm::MediaPlaybackAutoRepeatMode::Track
                     : mode == QLatin1String("Playlist") ? wm::MediaPlaybackAutoRepeatMode::List
                                                         : wm::MediaPlaybackAutoRepeatMode::None;
        withSession(id, [m](auto &s) { s.TryChangeAutoRepeatModeAsync(m); });
    }
    void setVolume(const QString &, double) override {} // SMTC has no per-app volume: the app uses the system volume.
    void raise(const QString &) override {}
    void refreshPosition(const QString &id) override
    {
        auto it = m_sessions.find(id);
        if (it != m_sessions.end())
            readTimeline(id, it.value()->session);
    }

private:
    // Revokers are move-only (and differ per event), so entries live behind a shared_ptr.
    struct Entry {
        wmc::GlobalSystemMediaTransportControlsSession session{nullptr};
        wmc::GlobalSystemMediaTransportControlsSession::MediaPropertiesChanged_revoker props;
        wmc::GlobalSystemMediaTransportControlsSession::PlaybackInfoChanged_revoker playback;
        wmc::GlobalSystemMediaTransportControlsSession::TimelinePropertiesChanged_revoker timeline;
        bool playing = false;
    };

    template<typename F>
    void withSession(const QString &id, F &&fn)
    {
        auto it = m_sessions.find(id);
        if (it == m_sessions.end())
            return;
        try {
            fn(it.value()->session);
        } catch (const winrt::hresult_error &) {
        }
    }

    void setManager(wmc::GlobalSystemMediaTransportControlsSessionManager manager)
    {
        m_manager = manager;
        QPointer<SmtcBackend> self(this);
        m_sessionsToken = m_manager.SessionsChanged(winrt::auto_revoke, [self](auto &&, auto &&) {
            QMetaObject::invokeMethod(qApp, [self] {
                if (self)
                    self->syncSessions();
            }, Qt::QueuedConnection);
        });
        syncSessions();
    }

    void syncSessions()
    {
        if (!m_manager)
            return;
        QSet<QString> alive;
        try {
            for (const auto &session : m_manager.GetSessions()) {
                const QString id = toQString(session.SourceAppUserModelId());
                alive.insert(id);
                if (!m_sessions.contains(id))
                    addSession(id, session);
            }
        } catch (const winrt::hresult_error &) {
            return;
        }
        const auto known = m_sessions.keys();
        for (const auto &id : known) {
            if (!alive.contains(id)) {
                m_sessions.remove(id);
                emit playerRemoved(id);
            }
        }
    }

    void addSession(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session)
    {
        auto entry = std::make_shared<Entry>();
        m_sessions.insert(id, entry);
        Entry &e = *entry;
        e.session = session;
        emit playerAdded(id, prettyName(id));
        QPointer<SmtcBackend> self(this);
        auto onGui = [self, id](auto fn) {
            QMetaObject::invokeMethod(qApp, [self, id, fn] {
                if (self && self->m_sessions.contains(id))
                    fn(self.data());
            }, Qt::QueuedConnection);
        };
        e.props = session.MediaPropertiesChanged(winrt::auto_revoke, [onGui, id](auto &&, auto &&) {
            onGui([id](SmtcBackend *b) { b->readProperties(id, b->m_sessions.value(id)->session); });
        });
        e.playback = session.PlaybackInfoChanged(winrt::auto_revoke, [onGui, id](auto &&, auto &&) {
            onGui([id](SmtcBackend *b) { b->readPlayback(id, b->m_sessions.value(id)->session); });
        });
        e.timeline = session.TimelinePropertiesChanged(winrt::auto_revoke, [onGui, id](auto &&, auto &&) {
            onGui([id](SmtcBackend *b) { b->readTimeline(id, b->m_sessions.value(id)->session); });
        });
        readProperties(id, session);
        readPlayback(id, session);
        readTimeline(id, session);
    }

    void readPlayback(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session)
    {
        try {
            const auto info = session.GetPlaybackInfo();
            const QString status = statusName(info.PlaybackStatus());
            if (auto e = m_sessions.value(id))
                e->playing = status == QLatin1String("Playing");
            PlayerFlags flags;
            if (const auto shuffle = info.IsShuffleActive())
                flags.shuffle = shuffle.Value();
            if (const auto repeat = info.AutoRepeatMode()) {
                flags.loop = repeat.Value() == wm::MediaPlaybackAutoRepeatMode::Track ? QStringLiteral("Track")
                           : repeat.Value() == wm::MediaPlaybackAutoRepeatMode::List ? QStringLiteral("Playlist")
                                                                                      : QStringLiteral("None");
            }
            if (const auto rate = info.PlaybackRate())
                flags.rate = rate.Value() > 0 ? rate.Value() : 1.0;
            const auto controls = info.Controls();
            flags.canSeek = controls.IsPlaybackPositionEnabled();
            flags.canShuffle = controls.IsShuffleEnabled();
            flags.canLoop = controls.IsRepeatEnabled();
            emit statusChanged(id, status);
            emit flagsChanged(id, flags);
        } catch (const winrt::hresult_error &) {
        }
    }

    void readTimeline(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session)
    {
        try {
            const auto t = session.GetTimelineProperties();
            qint64 pos = toMs(t.Position() - t.StartTime());
            // Many apps only update the timeline every few seconds: extrapolate from the last update.
            if (auto e = m_sessions.value(id); e && e->playing) {
                // DateTime counts 100 ns ticks since 1601-01-01 (FILETIME); convert to Unix milliseconds.
                const qint64 ticks = t.LastUpdatedTime().time_since_epoch().count();
                const qint64 updatedMs = (ticks - 116444736000000000LL) / 10000;
                const qint64 ago = QDateTime::currentMSecsSinceEpoch() - updatedMs;
                if (ago > 0 && ago < 6 * 3600 * 1000)
                    pos += ago;
            }
            m_lengths[id] = toMs(t.EndTime() - t.StartTime());
            // Already brought up to now: a seek shows as a big difference and jumps.
            emit positionReported(id, pos, 0);
        } catch (const winrt::hresult_error &) {
        }
    }

    void readProperties(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session)
    {
        QPointer<SmtcBackend> self(this);
        try {
            session.TryGetMediaPropertiesAsync().Completed(
                [self, id](wf::IAsyncOperation<wmc::GlobalSystemMediaTransportControlsSessionMediaProperties> const &op, wf::AsyncStatus status) {
                    if (status != wf::AsyncStatus::Completed)
                        return;
                    const auto props = op.GetResults();
                    TrackInfo t;
                    t.title = toQString(props.Title());
                    t.artist = toQString(props.Artist());
                    if (t.artist.isEmpty())
                        t.artist = toQString(props.AlbumArtist());
                    t.album = toQString(props.AlbumTitle());
                    const auto thumb = props.Thumbnail();
                    QMetaObject::invokeMethod(qApp, [self, id, t] {
                        if (!self || !self->m_sessions.contains(id))
                            return;
                        TrackInfo track = t;
                        track.lengthMs = self->m_lengths.value(id);
                        track.artUrl = self->m_art.value(id + QLatin1Char('|') + t.title + t.artist);
                        emit self->trackChanged(id, track);
                    }, Qt::QueuedConnection);
                    if (thumb)
                        readThumbnail(self, id, t, thumb);
                });
        } catch (const winrt::hresult_error &) {
        }
    }

    // Album art arrives as a stream: save it in the cache and hand out a file:// URL.
    static void readThumbnail(QPointer<SmtcBackend> self, const QString &id, const TrackInfo &t, const wss::IRandomAccessStreamReference &ref)
    {
        try {
            ref.OpenReadAsync().Completed([self, id, t](wf::IAsyncOperation<wss::IRandomAccessStreamWithContentType> const &op, wf::AsyncStatus status) {
                if (status != wf::AsyncStatus::Completed)
                    return;
                const auto stream = op.GetResults();
                const uint32_t size = uint32_t(std::min<uint64_t>(stream.Size(), 16u * 1024 * 1024));
                wss::DataReader reader(stream);
                reader.LoadAsync(size).Completed([self, id, t, reader](wf::IAsyncOperation<uint32_t> const &, wf::AsyncStatus st) {
                    if (st != wf::AsyncStatus::Completed)
                        return;
                    std::vector<uint8_t> bytes(reader.UnconsumedBufferLength());
                    reader.ReadBytes(bytes);
                    QByteArray data(reinterpret_cast<const char *>(bytes.data()), int(bytes.size()));
                    QMetaObject::invokeMethod(qApp, [self, id, t, data] {
                        if (!self || !self->m_sessions.contains(id) || data.isEmpty())
                            return;
                        const QString name = QString::fromLatin1(QCryptographicHash::hash(data, QCryptographicHash::Sha1).toHex());
                        const QString path = self->m_artDir + QLatin1Char('/') + name + QStringLiteral(".img");
                        if (!QFile::exists(path)) {
                            QFile f(path);
                            if (f.open(QIODevice::WriteOnly))
                                f.write(data);
                        }
                        const QString url = QUrl::fromLocalFile(path).toString();
                        self->m_art.insert(id + QLatin1Char('|') + t.title + t.artist, url);
                        TrackInfo track = t;
                        track.lengthMs = self->m_lengths.value(id);
                        track.artUrl = url;
                        emit self->trackChanged(id, track);
                    }, Qt::QueuedConnection);
                });
            });
        } catch (const winrt::hresult_error &) {
        }
    }

    wmc::GlobalSystemMediaTransportControlsSessionManager m_manager{nullptr};
    wmc::GlobalSystemMediaTransportControlsSessionManager::SessionsChanged_revoker m_sessionsToken;
    QHash<QString, std::shared_ptr<Entry>> m_sessions;
    QHash<QString, qint64> m_lengths;
    QHash<QString, QString> m_art;
    QString m_artDir;
};
} // namespace

MediaBackend *createMediaBackend(QObject *parent)
{
    return new SmtcBackend(parent);
}

#include "smtcbackend.moc"
