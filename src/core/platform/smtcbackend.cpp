// Windows: System Media Transport Controls (the media flyout next to the volume control).
// Spotify, Chrome/Edge/Firefox (YouTube, YT Music, Spotify Web…), Windows Media Player, VLC 4,
// and every app that shows up there.
// C++/WinRT first, before Qt's keyword macros (emit, signals…) are defined.
#include <map>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.Control.h>
#include <winrt/Windows.Media.h>
#include <winrt/Windows.Storage.Streams.h>

#include "mediacontroller.h"
#include "programs_win.h"
#include "smtc.h"

#include <shellapi.h>

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QHash>
#include <QSet>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

#include <algorithm>
#include <chrono>
#include <memory>
#include <utility>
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
        m_again.setSingleShot(true);
        connect(&m_again, &QTimer::timeout, this, &SmtcBackend::askForManager);
        m_look.setInterval(15'000);
        connect(&m_look, &QTimer::timeout, this, &SmtcBackend::lookAgain);
        m_look.start();
        askForManager();
    }

    ~SmtcBackend() override
    {
        m_gui.close();
        m_sessionsToken.revoke();
        m_sessions.clear();
    }

    void playPause(const QString &id) override { withSession(id, [](auto &s) { s.TryTogglePlayPauseAsync(); }); }
    void next(const QString &id) override { withSession(id, [](auto &s) { s.TrySkipNextAsync(); }); }
    void previous(const QString &id) override { withSession(id, [](auto &s) { s.TrySkipPreviousAsync(); }); }
    void seek(const QString &id, qint64 ms, qint64, const QString &) override
    {
        // In ticks of 100 ns, from where the song starts (see readTimeline).
        withSession(id, [ms, id, gui = m_gui](auto &s) {
            const auto t = s.GetTimelineProperties();
            s.TryChangePlaybackPositionAsync((t ? t.StartTime().count() : 0) + ms * 10000)
                .Completed([id, gui](wf::IAsyncOperation<bool> const &op, wf::AsyncStatus status) {
                    bool moved = false;
                    try {
                        moved = status == wf::AsyncStatus::Completed && op.GetResults();
                    } catch (const winrt::hresult_error &) {
                    }
                    if (!moved) // it stays where it was: so does what is shown
                        gui.post([id](SmtcBackend *self) { self->refreshPosition(id); });
                });
        });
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
    // Its window comes forward. An app that waits beside the clock without one is started again, and so
    // is one of the Store (the way the Start menu does it): the copy already running answers.
    void raise(const QString &id) override
    {
        struct Search {
            QString app, program;
            HWND window = nullptr;
        } search{SourceFilter::appKey(id)};
        const bool fromTheStore = id.contains(QLatin1Char('!'));
        if (!fromTheStore) {
            EnumWindows([](HWND window, LPARAM data) -> BOOL { // the ones in front first
                auto *wanted = reinterpret_cast<Search *>(data);
                DWORD pid = 0;
                GetWindowThreadProcessId(window, &pid);
                const QString file = programFile(pid);
                if (!SourceFilter::runs(wanted->app, programName(file)))
                    return TRUE;
                if (wanted->program.isEmpty())
                    wanted->program = file;
                if (!IsWindowVisible(window) || GetWindow(window, GW_OWNER) || GetWindowTextLengthW(window) == 0
                    || (GetWindowLongPtrW(window, GWL_EXSTYLE) & WS_EX_TOOLWINDOW))
                    return TRUE;
                wanted->window = window;
                return FALSE;
            }, reinterpret_cast<LPARAM>(&search));
        }
        if (search.window) {
            if (IsIconic(search.window))
                ShowWindow(search.window, SW_RESTORE);
            SetForegroundWindow(search.window);
            return;
        }
        const std::wstring file = (search.program.isEmpty() ? QStringLiteral("shell:AppsFolder\\") + id
                                                            : QDir::toNativeSeparators(search.program)).toStdWString();
        SHELLEXECUTEINFOW info{};
        info.cbSize = sizeof(info);
        info.fMask = SEE_MASK_FLAG_NO_UI; // (an app the Start menu doesn't know: nothing happens)
        info.lpFile = file.c_str();
        info.nShow = SW_SHOWNORMAL;
        ShellExecuteExW(&info);
    }
    void refreshPosition(const QString &id) override
    {
        if (const auto entry = m_sessions.value(id))
            readTimeline(id, entry->session);
    }

private:
    // Revokers are move-only (and differ per event), so entries live behind a shared_ptr.
    struct Entry {
        wmc::GlobalSystemMediaTransportControlsSession session{nullptr};
        wmc::GlobalSystemMediaTransportControlsSession::MediaPropertiesChanged_revoker props;
        wmc::GlobalSystemMediaTransportControlsSession::PlaybackInfoChanged_revoker playback;
        wmc::GlobalSystemMediaTransportControlsSession::TimelinePropertiesChanged_revoker timeline;
        Smtc::Song song;
        Smtc::Timeline timing;
        int misses = 0;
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

    void askForManager()
    {
        using Manager = wmc::GlobalSystemMediaTransportControlsSessionManager;
        m_again.start(30'000); // (if no answer comes at all)
        const auto gui = m_gui;
        try {
            Manager::RequestAsync().Completed([gui](wf::IAsyncOperation<Manager> const &op, wf::AsyncStatus status) {
                Manager manager{nullptr};
                try {
                    if (status == wf::AsyncStatus::Completed)
                        manager = op.GetResults();
                } catch (const winrt::hresult_error &) {
                }
                gui.post([manager](SmtcBackend *self) { self->setManager(manager); });
            });
        } catch (const winrt::hresult_class_not_registered &) {
            // Windows without its media features (the N editions): the app still works, just without media info.
            m_again.stop();
        } catch (const winrt::hresult_error &) {
            m_again.stop();
            askAgainSoon();
        }
    }

    // The service that knows what plays may not be up yet when the app starts with Windows, and
    // may restart under it: what was known stays, and it is asked again, less and less often.
    void askAgainSoon()
    {
        if (m_again.isActive())
            return;
        m_again.start(m_wait);
        m_wait = std::min(m_wait * 2, 60'000);
    }

    // What Windows tells can get lost, above all after the computer slept: now and then it is asked
    // whether it still plays, and once a minute what it plays and which apps there are.
    void lookAgain()
    {
        const bool everything = ++m_looks % 4 == 0;
        if (everything)
            syncSessions();
        const auto sessions = m_sessions;
        for (auto it = sessions.cbegin(); it != sessions.cend(); ++it) {
            readPlayback(it.key(), it.value()->session);
            if (everything)
                readProperties(it.key(), it.value()->session);
        }
    }

    void setManager(wmc::GlobalSystemMediaTransportControlsSessionManager manager)
    {
        m_again.stop();
        if (!manager) {
            askAgainSoon();
            return;
        }
        m_manager = manager;
        const auto gui = m_gui;
        try {
            m_sessionsToken = m_manager.SessionsChanged(winrt::auto_revoke, [gui](auto &&, auto &&) {
                gui.post([](SmtcBackend *self) { self->syncSessions(); });
            });
        } catch (const winrt::hresult_error &) {
            askAgainSoon(); // nobody would tell when an app starts or ends
        }
        syncSessions();
    }

    void syncSessions()
    {
        if (!m_manager)
            return;
        // One per app: the one already followed while it lives, or the first of its sessions.
        std::map<QString, wmc::GlobalSystemMediaTransportControlsSession> alive;
        try {
            for (const auto &session : m_manager.GetSessions()) {
                const QString id = toQString(session.SourceAppUserModelId());
                const auto followed = m_sessions.value(id);
                if (!alive.count(id) || (followed && followed->session == session))
                    alive.insert_or_assign(id, session);
            }
        } catch (const winrt::hresult_error &) {
            askAgainSoon();
            return;
        }
        for (const auto &[id, session] : alive) {
            const auto followed = m_sessions.value(id);
            // A browser closes its session with the tab and opens another under the same name.
            if (!followed || followed->session != session) {
                try {
                    follow(id, session);
                } catch (const winrt::hresult_error &) {
                    askAgainSoon();
                }
            }
        }
        const auto known = m_sessions.keys();
        for (const auto &id : known) {
            if (!alive.count(id)) {
                m_sessions.remove(id);
                emit playerRemoved(id);
            }
        }
    }

    void follow(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session)
    {
        auto entry = std::make_shared<Entry>();
        // The same app again: what was known stays until the new session answers, so the cover doesn't blink.
        if (const auto before = m_sessions.value(id)) {
            entry->song.track = before->song.track;
            entry->timing = before->timing;
        }
        Entry &e = *entry;
        e.session = session;
        const auto gui = m_gui;
        std::weak_ptr<Entry> original = entry;
        auto onGui = [gui, id, original](auto fn) {
            gui.post([id, original, fn](SmtcBackend *self) {
                if (auto live = original.lock(); live && self->m_sessions.value(id) == live)
                    fn(self);
            });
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
        const bool added = !m_sessions.contains(id);
        m_sessions.insert(id, entry);
        if (added)
            emit playerAdded(id, SourceFilter::displayName(id));
        readProperties(id, session);
        readPlayback(id, session);
        readTimeline(id, session);
    }

    void readPlayback(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session)
    {
        try {
            const auto info = session.GetPlaybackInfo();
            if (!info)
                return;
            const QString status = statusName(info.PlaybackStatus());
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
            if (!t)
                return;
            const qint64 pos = toMs(t.Position() - t.StartTime());
            // DateTime counts 100 ns ticks since 1601-01-01 (FILETIME).
            const qint64 ticks = t.LastUpdatedTime().time_since_epoch().count();
            const qint64 updatedMs = (ticks - 116444736000000000LL) / 10000;
            const auto e = m_sessions.value(id);
            if (!e)
                return;
            const qint64 age = e->timing.age(updatedMs, pos, QDateTime::currentMSecsSinceEpoch());
            const qint64 length = qMax<qint64>(0, toMs(t.EndTime() - t.StartTime()));
            if (e->song.track.lengthMs != length) {
                e->song.track.lengthMs = length;
                emit lengthChanged(id, length);
            }
            emit positionReported(id, pos, age); // the controller knows the playback speed
            m_wait = kFirstWait;
        } catch (const winrt::hresult_error &) {
            askAgainSoon(); // (asked every second while it plays: the first to notice that the service is gone)
        }
    }

    void readProperties(const QString &id, const wmc::GlobalSystemMediaTransportControlsSession &session, bool again = false)
    {
        const auto gui = m_gui;
        // Never reuse a request number, even when the same app closes and opens again.
        const quint64 request = ++m_nextRequest;
        const auto entry = m_sessions.value(id);
        entry->song.request = request;
        if (!again)
            entry->misses = 0;
        try {
            session.TryGetMediaPropertiesAsync().Completed(
                [gui, id, request](wf::IAsyncOperation<wmc::GlobalSystemMediaTransportControlsSessionMediaProperties> const &op, wf::AsyncStatus status) {
                    const auto again = [gui, id, request] { gui.post([id, request](SmtcBackend *self) { self->missed(id, request); }); };
                    try {
                        const auto props = status == wf::AsyncStatus::Completed ? op.GetResults() : nullptr;
                        if (!props) {
                            again();
                            return;
                        }
                        TrackInfo t;
                        t.title = toQString(props.Title());
                        t.artist = toQString(props.Artist());
                        if (t.artist.isEmpty())
                            t.artist = toQString(props.AlbumArtist());
                        t.album = toQString(props.AlbumTitle());
                        gui.post([id, request, t](SmtcBackend *self) {
                            auto e = self->m_sessions.value(id);
                            if (e && e->song.update(request, t))
                                emit self->trackChanged(id, e->song.track);
                        });
                        if (const auto thumb = props.Thumbnail())
                            readThumbnail(gui, id, request, thumb);
                    } catch (const winrt::hresult_error &) {
                        again();
                    }
                });
        } catch (const winrt::hresult_error &) {
            missed(id, request);
        }
    }

    // An app in the middle of changing songs may not answer: it is asked again a moment later.
    void missed(const QString &id, quint64 request)
    {
        const auto entry = m_sessions.value(id);
        if (!entry || entry->song.request != request || ++entry->misses > 5)
            return;
        QTimer::singleShot(500 * entry->misses, this, [this, id, request] {
            const auto now = m_sessions.value(id);
            if (now && now->song.request == request)
                readProperties(id, now->session, true);
        });
    }

    // Album art arrives as a stream: save it in the cache and hand out a file:// URL.
    static void readThumbnail(Smtc::Gui<SmtcBackend> gui, const QString &id, quint64 request, const wss::IRandomAccessStreamReference &ref)
    {
        try {
            ref.OpenReadAsync().Completed([gui, id, request](wf::IAsyncOperation<wss::IRandomAccessStreamWithContentType> const &op, wf::AsyncStatus status) {
                if (status != wf::AsyncStatus::Completed)
                    return;
                const auto stream = op.GetResults();
                if (!stream)
                    return;
                const uint64_t bytesToRead = stream.Size();
                if (!bytesToRead || bytesToRead > 16u * 1024 * 1024)
                    return;
                const uint32_t size = uint32_t(bytesToRead);
                wss::DataReader reader(stream);
                reader.LoadAsync(size).Completed([gui, id, request, reader, size](wf::IAsyncOperation<uint32_t> const &, wf::AsyncStatus st) {
                    if (st != wf::AsyncStatus::Completed || reader.UnconsumedBufferLength() != size)
                        return;
                    std::vector<uint8_t> bytes(reader.UnconsumedBufferLength());
                    reader.ReadBytes(bytes);
                    QByteArray data(reinterpret_cast<const char *>(bytes.data()), int(bytes.size()));
                    gui.post([id, request, data](SmtcBackend *self) {
                        auto e = self->m_sessions.value(id);
                        if (!e || !e->song.updateArt(request, self->m_artDir, data))
                            return;
                        QSet<QString> inUse;
                        for (const auto &entry : std::as_const(self->m_sessions))
                            inUse.insert(entry->song.track.artUrl);
                        if (auto *media = MediaController::instance())
                            inUse.insert(media->artUrl()); // a song held while a video plays
                        Smtc::trimArt(self->m_artDir, inUse);
                        emit self->trackChanged(id, e->song.track);
                    });
                });
            });
        } catch (const winrt::hresult_error &) {
        }
    }

    static constexpr int kFirstWait = 2000;
    Smtc::Gui<SmtcBackend> m_gui{this};
    QTimer m_again, m_look{this};
    int m_wait = kFirstWait, m_looks = 0;
    wmc::GlobalSystemMediaTransportControlsSessionManager m_manager{nullptr};
    wmc::GlobalSystemMediaTransportControlsSessionManager::SessionsChanged_revoker m_sessionsToken;
    QHash<QString, std::shared_ptr<Entry>> m_sessions;
    quint64 m_nextRequest = 0;
    QString m_artDir;
};
} // namespace

MediaBackend *createMediaBackend(QObject *parent)
{
    return new SmtcBackend(parent);
}

#include "smtcbackend.moc"
