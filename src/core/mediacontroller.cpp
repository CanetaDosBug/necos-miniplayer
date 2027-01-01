#include "mediacontroller.h"
#include "appvolume.h"
#include "autoswitch.h"
#include "browserbridge.h"
#include "likedsongs.h"
#include "systemvolume.h"

#include <QDesktopServices>
#include <QFile>
#include <QFuture>
#include <QJSEngine>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPromise>
#include <QSettings>
#include <QThreadPool>
#include <QUrl>
#include <algorithm>
#include <array>
#include <cmath>
#include <utility>

MediaController *MediaController::s_instance = nullptr;

// A browser tab reported by the extension (its app, for the source rules, is the browser).
static bool isTab(const QString &id) { return id.startsWith(QLatin1String("neco-tab:")); }
// How a picked tab is kept in the settings (not a player id: those are never written for tabs).
static const QLatin1String kTabChoice("tab-of:");
// A site still showing the old ♥ by then refused it. (A little less than the bridge waits before
// it tells the site's answer again, kSettleMs: that answer always counts.)
static constexpr qint64 kLikeAnswerMs = 1400;

MediaController *MediaController::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new MediaController(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

MediaController::MediaController(QObject *parent, MediaBackend *backend)
    : QObject(parent)
    , m_palette(defaultPalette())
{
    s_instance = this;
    m_preferred = QSettings().value(QStringLiteral("media/preferred")).toString();
    if (m_preferred.startsWith(kTabChoice))
        m_preferredTab = m_preferred.mid(kTabChoice.size());
    if (!m_preferredTab.isEmpty() || isTab(m_preferred)) // an old tab id names nothing any more
        m_preferred.clear();
    m_shownPreferred = preferredPlayer();
    m_filterSources = QSettings().value(QStringLiteral("sources/filter"), true).toBool();

    // Position is extrapolated locally; the player itself is only asked once per second.
    m_tick.setInterval(250);
    connect(&m_tick, &QTimer::timeout, this, &MediaController::positionChanged);
    m_poll.setInterval(1000);
    connect(&m_poll, &QTimer::timeout, this, [this] {
        if (auto *b = backendFor(m_active))
            b->refreshPosition(m_active);
    });
    connect(this, &MediaController::metadataChanged, this, &MediaController::updatePalette);

    m_systemVolume = new SystemVolume(this);
    connect(m_systemVolume, &SystemVolume::changed, this, &MediaController::systemVolumeChanged);
    m_volumePoll.setInterval(2000);
    connect(&m_volumePoll, &QTimer::timeout, m_systemVolume, &SystemVolume::refresh);
    connect(m_systemVolume, &SystemVolume::stirred, m_systemVolume, &SystemVolume::refresh);
    // Asked every two seconds only where nobody tells when it changes.
    connect(m_systemVolume, &SystemVolume::listeningChanged, this, [this] {
        if (m_watchVolume && !m_systemVolume->listening())
            m_volumePoll.start();
        else
            m_volumePoll.stop();
    });
    m_appVolume = new AppVolume(this);
    connect(m_appVolume, &AppVolume::noStream, this, &MediaController::changeSystemVolume);
    connect(m_appVolume, &AppVolume::changed, this, &MediaController::appVolumeChanged);
    connect(&m_volumePoll, &QTimer::timeout, m_appVolume, &AppVolume::refresh);
    connect(m_systemVolume, &SystemVolume::stirred, m_appVolume, &AppVolume::refresh);
    m_liked = new LikedSongs(this);
    connect(m_liked, &LikedSongs::saveFailed, this, &MediaController::likeSaveFailed);
    connect(m_liked, &LikedSongs::changed, this, &MediaController::likedChanged);
    connect(this, &MediaController::metadataChanged, this, &MediaController::likedChanged);

    addBackend(backend ? backend : createMediaBackend(this));
}

void MediaController::addBackend(MediaBackend *backend)
{
    if (!backend || m_backends.contains(backend))
        return;
    if (!backend->parent())
        backend->setParent(this);
    m_backends << backend;
    connectBackend(backend);
}

MediaController::~MediaController()
{
    if (s_instance == this)
        s_instance = nullptr;
}

void MediaController::connectBackend(MediaBackend *backend)
{
    connect(backend, &MediaBackend::playerAdded, this, [this, backend](const QString &id, const QString &identity) {
        m_owner.insert(id, backend);
        Player &p = m_players[id];
        if (p.identity.isEmpty())
            p.identity = identity;
        if (!isTab(id)) // "Spotify (Brave)" is a tab: the app's name stays "Brave"
            remember(id, p.identity);
        emit playersChanged();
        emit sourcesChanged();
        chooseActive();
    });
    connect(backend, &MediaBackend::playerRemoved, this, [this](const QString &id) {
        m_owner.remove(id);
        if (const auto it = m_players.find(id); it != m_players.end())
            keepLike(*it);
        if (m_players.remove(id)) {
            emit playersChanged();
            emit sourcesChanged();
            chooseActive();
        }
    });
    connect(backend, &MediaBackend::processIdChanged, this, [this](const QString &id) {
        if (id == m_active)
            retargetAppVolume();
    });
    connect(backend, &MediaBackend::identityChanged, this, [this](const QString &id, const QString &identity) {
        auto it = m_players.find(id);
        if (it == m_players.end() || it->identity == identity)
            return;
        it->identity = identity;
        const bool carried = remember(id, identity);
        emit playersChanged();
        emit sourcesChanged();
        if (id == m_active) {
            emit activePlayerChanged();
            retargetAppVolume();
        }
        if (carried)
            chooseActive();
    });
    connect(backend, &MediaBackend::trackChanged, this, [this](const QString &id, const TrackInfo &track) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        const bool wasPlaying = playing(), couldSeek = canSeek();
        const bool newTrack = it->track.trackId != track.trackId || it->track.title != track.title || it->track.artist != track.artist;
        const bool wasAllowed = passes(id, it->track);
        const bool allowedNow = passes(id, track);
        if (allowedNow) {
            it->holding = false;
        } else if (!it->holding && !it->track.title.isEmpty() && wasAllowed
                   && m_filter.rule(SourceFilter::appKey(id)) == SourceFilter::MusicOnly) {
            // The source moved on from a song to something filtered: keep the song, paused where it was.
            const qint64 ms = it->extrapolated();
            it->held = it->track;
            it->heldPositionMs = it->track.lengthMs > 0 ? qBound<qint64>(0, ms, it->track.lengthMs) : qMax<qint64>(0, ms);
            it->holding = true;
        }
        it->track = track;
        // Music that plays counts as "played last", even when the status didn't change (a browser
        // going back from a video to the song it was playing).
        if ((newTrack || !wasAllowed) && allowedNow && it->status == QLatin1String("Playing"))
            it->lastPlayingAt = ++m_playOrder;
        if (newTrack) {
            keepLike(*it);
            // A new song: the old position is meaningless until the player tells us otherwise.
            it->positionMs = 0;
            it->positionClock.restart();
            it->skewMs = 0;
            if (auto *b = backendFor(id))
                b->refreshPosition(id);
        }
        const QString before = m_active;
        chooseActive(); // a browser tab switching from a song to a video may stop being allowed
        if (id == m_active && before == m_active && !m_demoMode) {
            emit metadataChanged();
            if (playing() != wasPlaying || canSeek() != couldSeek)
                emit statusChanged();
            emit positionChanged();
            if (newTrack)
                emit positionJumped();
        }
    });
    connect(backend, &MediaBackend::statusChanged, this, [this](const QString &id, const QString &status) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        if (it->status == status)
            return;
        // Freeze the extrapolated position at the moment the status changes.
        it->settle();
        it->status = status;
        if (status == QLatin1String("Playing") && !it->holding)
            it->lastPlayingAt = ++m_playOrder;
        const QString before = m_active;
        chooseActive();
        if (id == m_active && before == m_active && !m_demoMode) {
            emit statusChanged();
            emit positionChanged();
        }
    });
    connect(backend, &MediaBackend::positionChanged, this, [this](const QString &id, qint64 ms) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        it->positionMs = qMax<qint64>(0, ms);
        it->positionClock.restart();
        it->skewMs = 0;
        if (id == m_active && !m_demoMode) {
            emit positionChanged();
            emit positionJumped();
        }
    });
    connect(backend, &MediaBackend::lengthChanged, this, [this](const QString &id, qint64 ms) {
        auto it = m_players.find(id);
        if (it == m_players.end() || it->track.lengthMs == ms)
            return;
        it->track.lengthMs = ms;
        if (id == m_active && !it->holding && !m_demoMode) {
            emit metadataChanged();
            emit positionChanged();
        }
    });
    connect(backend, &MediaBackend::positionReported, this, [this](const QString &id, qint64 ms, qint64 ageMs) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        const bool playing = it->status == QLatin1String("Playing");
        const qint64 reported = qMax<qint64>(0, ms + (playing ? qint64(qMax<qint64>(0, ageMs) * it->flags.rate) : 0));
        const qint64 shown = it->extrapolated();
        const qint64 diff = shown - reported;
        const bool jump = !playing || std::abs(diff) >= 1000;
        it->positionMs = reported;
        it->positionClock.restart();
        // Close enough: keep showing where we were and drift onto the player's clock. Fading over
        // at least twice the difference (in song time: longer at a slower speed) keeps the
        // position moving forward the whole time. Stopped (speed 0): straight to the player's.
        const double rate = it->flags.rate;
        it->skewMs = jump || rate <= 0 ? 0 : double(diff);
        it->skewDurMs = rate > 0 ? std::max<qint64>(500, qint64(std::ceil(2 * std::abs(diff) / rate))) : 0;
        if (id == m_active && !m_demoMode) {
            emit positionChanged();
            if (jump && std::abs(diff) >= 1000)
                emit positionJumped();
        }
    });
    connect(backend, &MediaBackend::flagsChanged, this, [this](const QString &id, const PlayerFlags &flags) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        // A new speed counts from now: the time played so far was at the old one.
        if (flags.rate != it->flags.rate)
            it->settle();
        const bool volumeMoved = flags.canVolume || it->flags.canVolume;
        it->flags = flags;
        if (it->asked && flags.liked >= 0) {
            if ((flags.liked == 1) == it->asked->on)
                keepLike(*it);
            else if (it->asked->since.elapsed() >= kLikeAnswerMs) // it said no
                it->asked.reset();
            else // an intermediate report, possibly for the first of two clicks
                it->flags.liked = int(it->asked->on);
        }
        if (id == m_active && !m_demoMode) {
            emit statusChanged();
            emit likedChanged();
            if (volumeMoved) // the site's, or the browser's again when the site stops telling
                emit appVolumeChanged();
        }
    });
}

const MediaController::Player *MediaController::cur() const
{
    if (m_demoMode)
        return nullptr;
    auto it = m_players.constFind(m_active);
    return it == m_players.constEnd() ? nullptr : &it.value();
}

QStringList MediaController::players() const
{
    if (m_demoMode)
        return {};
    auto keys = m_players.keys();
    keys.sort();
    return keys;
}

QStringList MediaController::playerNames() const
{
    QStringList out;
    for (const auto &k : players())
        out << m_players.value(k).identity;
    return out;
}

QString MediaController::playerName() const { return cur() ? cur()->identity : QString(); }

QString MediaController::preferredPlayer() const
{
    if (m_preferredTab.isEmpty() || m_players.contains(m_preferred))
        return m_preferred;
    // The picked tab's browser and site, in whichever tab has them now (the playing one first).
    QString pick;
    qint64 best = -1;
    for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
        if (!isTab(it.key()) || it->identity != m_preferredTab)
            continue;
        const qint64 score = (it->status == QLatin1String("Playing") ? 100'000'000'000'000LL : 0) + it->lastPlayingAt;
        if (score > best || (score == best && it.key() < pick)) {
            best = score;
            pick = it.key();
        }
    }
    // Not there now: still a choice, not "automatic".
    return pick.isEmpty() ? kTabChoice + m_preferredTab : pick;
}

void MediaController::setPreferredPlayer(const QString &id)
{
    if (preferredPlayer() == id)
        return;
    m_preferred = id;
    m_preferredTab = isTab(id) ? m_players.value(id).identity : QString();
    QSettings().setValue(QStringLiteral("media/preferred"), m_preferredTab.isEmpty() ? id : kTabChoice + m_preferredTab);
    m_shownPreferred = preferredPlayer();
    emit preferredPlayerChanged();
    releaseHolds();
    chooseActive();
}

void MediaController::setDemoMode(bool on)
{
    if (on == m_demoMode)
        return;
    m_demoMode = on;
    retargetAppVolume();
    chooseActive(); // stop the position timers, or restart them on leaving demo mode
    emit demoModeChanged();
    emit playersChanged();
    emit activePlayerChanged();
    emit metadataChanged();
    emit statusChanged();
    emit positionChanged();
}

QString MediaController::title() const
{
    const QString t = cur() ? cur()->shownTrack().title : QString();
    return t.trimmed().isEmpty() ? QString() : t;
}
QString MediaController::artist() const { return cur() ? cur()->shownTrack().artist : QString(); }
QString MediaController::album() const { return cur() ? cur()->shownTrack().album : QString(); }
QString MediaController::artUrl() const { return cur() ? cur()->shownTrack().artUrl : QString(); }
qint64 MediaController::length() const { return cur() ? cur()->shownTrack().lengthMs : 0; }

qint64 MediaController::Player::extrapolated() const
{
    double ms = double(positionMs);
    if (status == QLatin1String("Playing") && positionClock.isValid()) {
        const double t = double(positionClock.elapsed());
        ms += t * flags.rate;
        if (skewMs != 0 && t < skewDurMs)
            ms += skewMs * (1.0 - t / double(skewDurMs));
    }
    return qint64(std::llround(ms));
}

void MediaController::Player::settle()
{
    positionMs = qMax<qint64>(0, extrapolated());
    positionClock.restart();
    skewMs = 0;
}

qint64 MediaController::position() const
{
    const auto *p = cur();
    if (!p)
        return 0;
    if (p->holding)
        return p->heldPositionMs;
    const qint64 ms = p->extrapolated();
    const qint64 len = p->track.lengthMs;
    return len > 0 ? qBound<qint64>(0, ms, len) : qMax<qint64>(0, ms);
}

bool MediaController::playing() const { return cur() && cur()->shownStatus() == QLatin1String("Playing"); }
bool MediaController::shuffle() const { return cur() && cur()->flags.shuffle; }
QString MediaController::loopStatus() const { return cur() ? cur()->flags.loop : QStringLiteral("None"); }
bool MediaController::canShuffle() const { return cur() && cur()->flags.canShuffle; }
bool MediaController::canLoop() const { return cur() && cur()->flags.canLoop; }
double MediaController::volume() const { return cur() ? cur()->flags.volume : 1.0; }
bool MediaController::canSeek() const { return cur() && !cur()->holding && cur()->flags.canSeek; }
double MediaController::rate() const { return cur() ? cur()->flags.rate : 1.0; }

bool MediaController::needsExtension() const
{
    return cur() && !isTab(m_active) && SourceFilter::isBrowser(SourceFilter::appKey(m_active));
}

bool MediaController::likesInApp() const { return cur() && !cur()->holding && cur()->flags.liked >= 0; }

void MediaController::setBridge(BrowserBridge *bridge)
{
    if (m_bridge)
        m_bridge->disconnect(this);
    m_bridge = bridge;
    if (!bridge)
        return;
    addBackend(bridge->backend());
    connect(bridge, &QObject::destroyed, this, [this] { m_bridge = nullptr; });
    // A tab now plays what the browser's system player shows (or stopped): which one is shown
    // may change.
    connect(bridge, &BrowserBridge::tabsChanged, this, [this] {
        emit playersChanged();
        chooseActive();
    });
}

void MediaController::playPause()
{
    if (auto *b = cur() ? backendFor(m_active) : nullptr)
        b->playPause(m_active);
}

void MediaController::next()
{
    if (auto *b = cur() ? backendFor(m_active) : nullptr)
        b->next(m_active);
}

void MediaController::previous()
{
    if (auto *b = cur() ? backendFor(m_active) : nullptr)
        b->previous(m_active);
}

void MediaController::seek(qint64 ms)
{
    auto *b = cur() ? backendFor(m_active) : nullptr;
    if (!b || cur()->holding)
        return;
    Player &p = m_players[m_active];
    ms = p.track.lengthMs > 0 ? qBound<qint64>(0, ms, p.track.lengthMs) : qMax<qint64>(0, ms);
    b->seek(m_active, ms, position(), p.track.trackId);
    if (!p.flags.canSeek)
        return; // it says it can't: if it does all the same, it tells where it is
    p.positionMs = ms;
    p.positionClock.restart();
    p.skewMs = 0;
    emit positionChanged();
    emit positionJumped();
}

void MediaController::seekBy(qint64 deltaMs) { seek(position() + deltaMs); }

void MediaController::toggleShuffle()
{
    const Player *p = cur();
    if (auto *b = p && p->flags.canShuffle ? backendFor(m_active) : nullptr)
        b->setShuffle(m_active, !shuffle());
}

void MediaController::cycleLoop()
{
    const Player *p = cur();
    if (!p)
        return;
    const auto l = loopStatus();
    const QString next = l == QLatin1String("None") ? QStringLiteral("Playlist")
                       : l == QLatin1String("Playlist") ? QStringLiteral("Track") : QStringLiteral("None");
    if (auto *b = p->flags.canLoop ? backendFor(m_active) : nullptr)
        b->setLoop(m_active, next);
}

void MediaController::setVolume(double v)
{
    if (auto *b = cur() ? backendFor(m_active) : nullptr)
        b->setVolume(m_active, qBound(0.0, v, 1.0));
}

void MediaController::raise()
{
    if (auto *b = cur() ? backendFor(m_active) : nullptr)
        b->raise(m_active);
}

// Whether it brought what was chosen for it under the name it had before.
bool MediaController::remember(const QString &id, const QString &name)
{
    const QString former = m_filter.remember(id, name);
    if (!former.isEmpty())
        AutoSwitch::alsoFor(former, SourceFilter::appKey(id));
    return !former.isEmpty();
}

bool MediaController::passes(const QString &id, const TrackInfo &track) const
{
    // A tab picked by hand is wanted, song or video (unless its browser is blocked).
    return !m_filterSources || m_filter.allows(id, track)
           || (isTab(id) && id == preferredPlayer() && m_filter.rule(SourceFilter::appKey(id)) != SourceFilter::Never);
}

bool MediaController::allowed(const QString &id) const
{
    const auto it = m_players.constFind(id);
    if (it == m_players.cend())
        return false;
    // The browser's system player playing what one of its tabs reports: the tab stands for it.
    const QString app = SourceFilter::appKey(id);
    if (m_bridge && !isTab(id) && SourceFilter::isBrowser(app) && m_bridge->match(it->track, app))
        return false;
    return passes(id, it->track) || (it->holding && m_filter.rule(SourceFilter::appKey(id)) == SourceFilter::MusicOnly);
}

// The filter or a rule changed: a source that now passes shows what it really plays again.
void MediaController::releaseHolds()
{
    for (auto it = m_players.begin(); it != m_players.end(); ++it) {
        if (it->holding && passes(it.key(), it->track))
            it->holding = false;
    }
}

void MediaController::chooseActive()
{
    QString pick;
    const QString preferred = preferredPlayer();
    if (preferred != m_shownPreferred) {
        m_shownPreferred = preferred;
        emit preferredPlayerChanged();
    }
    if (m_players.contains(preferred) && allowed(preferred)) {
        pick = preferred;
    } else {
        // Playing > paused > stopped; ties go to whoever played most recently. Filtered-out
        // sources (a video in a browser, an app you blocked) are ignored altogether.
        qint64 best = -1;
        for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
            if (!allowed(it.key()))
                continue;
            const QString status = it->shownStatus();
            const int tier = status == QLatin1String("Playing") ? 2 : status == QLatin1String("Paused") ? 1 : 0;
            const qint64 score = tier * 100'000'000'000'000LL + it->lastPlayingAt;
            if (score > best || (score == best && it.key() < pick)) {
                best = score;
                pick = it.key();
            }
        }
    }
    if (pick != m_active) {
        m_active = pick;
        retargetAppVolume();
        emit appVolumeChanged();
        emit likedChanged();
        emit activePlayerChanged();
        emit metadataChanged();
        emit statusChanged();
        emit positionChanged();
    }
    const bool run = playing();
    if (run && !m_tick.isActive()) {
        m_tick.start();
        m_poll.start();
    } else if (!run && m_tick.isActive()) {
        m_tick.stop();
        m_poll.stop();
    }
}

// -----------------------------------------------------------------------------------------------
// Album-art palette

MediaController::Palette MediaController::defaultPalette()
{
    return {QColor(0x8fa1b0), QColor(0x5f7182), QColor(0x1f262c), QColor(0xe4eaee), QColor(0x15131b), {0, 1}}; // no cover: a quiet slate
}

MediaController::Palette MediaController::paletteFromImage(const QImage &source)
{
    if (source.isNull())
        return defaultPalette();
    const QImage img = source.scaled(48, 48, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32);

    // The saturation that can be seen: next to black it is only the noise of the picture file, and a
    // black cover would come out lilac.
    auto saturation = [](const QColor &c) {
        const double s = c.hsvSaturationF();
        return s * std::clamp((s * c.valueF() - 0.02) / 0.06, 0.0, 1.0);
    };

    // Bucket pixels by hue/saturation/value and score them: frequent AND vivid colors win.
    struct Bucket {
        double r = 0, g = 0, b = 0, s = 0, v = 0;
        int n = 0;
    };
    QHash<int, Bucket> buckets;
    double sumR = 0, sumG = 0, sumB = 0, maxSat = 0;
    int counted = 0;
    std::array<int, 256> grays{};
    for (int y = 0; y < img.height(); ++y) {
        const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        for (int x = 0; x < img.width(); ++x) {
            const QRgb px = line[x];
            if (qAlpha(px) < 128)
                continue;
            const QColor c(px);
            const double s = saturation(c), h = s > 0 ? std::max(0.0, double(c.hsvHueF())) : 0, v = c.valueF();
            const int key = int(h * 18) * 100 + int(s * 3.999) * 10 + int(v * 3.999);
            Bucket &b = buckets[key];
            b.r += c.redF();
            b.g += c.greenF();
            b.b += c.blueF();
            b.s += s;
            b.v += v;
            ++b.n;
            sumR += c.redF();
            sumG += c.greenF();
            sumB += c.blueF();
            maxSat = std::max(maxSat, s);
            ++grays[size_t((299 * qRed(px) + 587 * qGreen(px) + 114 * qBlue(px)) / 1000)];
            ++counted;
        }
    }
    if (counted == 0)
        return defaultPalette();

    struct Candidate {
        QColor color;
        double score;
    };
    std::vector<Candidate> cands;
    for (const auto &b : std::as_const(buckets)) {
        const double s = b.s / b.n, v = b.v / b.n;
        const double vWeight = (v > 0.18 && v < 0.97) ? 1.0 : 0.25;
        cands.push_back({QColor::fromRgbF(float(b.r / b.n), float(b.g / b.n), float(b.b / b.n)), b.n * std::pow(0.12 + s, 1.4) * vWeight});
    }
    std::sort(cands.begin(), cands.end(), [](const Candidate &a, const Candidate &b) { return a.score > b.score; });

    Palette p;
    // A print has one ink: a cover that is all middle tones would be one gray blot. What is darker
    // than all but a few of its pixels counts as black, what is lighter as white. Half of the range
    // stays, or the noise of a plain cover would become the picture.
    int low = 0, high = 255;
    for (int n = grays[0]; n < counted * 0.02 && low < 255; n += grays[size_t(++low)]) { }
    for (int n = grays[255]; n < counted * 0.02 && high > 0; n += grays[size_t(--high)]) { }
    if (const int lacks = 128 - (high - low); lacks > 0) {
        low = std::clamp(low - lacks * low / std::max(1, low + 255 - high), 0, 127);
        high = low + 128;
    }
    p.tones = {low / 255.0, high / 255.0};
    if (maxSat < 0.12) { // black & white cover: neutral tones
        p.main = QColor::fromRgbF(float(sumR / counted), float(sumG / counted), float(sumB / counted));
        p.second = p.main.lighter(140);
    } else {
        p.main = cands.front().color;
        const double h0 = std::max(0.0, double(p.main.hsvHueF()));
        for (size_t i = 1; i < cands.size() && i < 24; ++i) {
            const QColor &c = cands[i].color;
            double dh = std::abs(double(c.hsvHueF()) - h0);
            dh = std::min(dh, 1.0 - dh);
            if (dh > 0.11 && saturation(c) > 0.15) {
                p.second = c;
                break;
            }
        }
        if (!p.second.isValid())
            p.second = QColor::fromHsvF(float(std::fmod(h0 + 0.08, 1.0)), p.main.hsvSaturationF(), std::min(1.0f, p.main.valueF() * 1.15f));
    }
    auto lift = [&saturation](QColor c) { // accent colors must stand out on dark backgrounds
        if (c.valueF() < 0.45f)
            c = QColor::fromHsvF(std::max(0.0f, c.hsvHueF()), float(saturation(c)), 0.62f);
        return c;
    };
    p.main = lift(p.main);
    p.second = lift(p.second);
    const float h = std::max(0.0f, p.main.hsvHueF());
    p.dark = QColor::fromHsvF(h, std::min(0.6f, p.main.hsvSaturationF()), 0.14f);
    p.light = QColor::fromHsvF(h, std::min(0.22f, p.main.hsvSaturationF()), 0.97f);
    // Text on the main color: whichever of the two reads better (the WCAG contrast formula).
    auto linear = [](double c) { return c <= 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4); };
    auto luminance = [&linear](const QColor &c) { return 0.2126 * linear(c.redF()) + 0.7152 * linear(c.greenF()) + 0.0722 * linear(c.blueF()); };
    const QColor ink(0x15, 0x13, 0x1b);
    const double on = luminance(p.main) + 0.05;
    p.text = on / (luminance(ink) + 0.05) > 1.05 / on ? ink : QColor(Qt::white);
    return p;
}

QVariantMap MediaController::colorsOf(const QUrl &picture)
{
    const QString path = picture.scheme() == QLatin1String("qrc") ? QLatin1Char(':') + picture.path() : picture.toLocalFile();
    static QHash<QString, QVariantMap> known; // only the bundled covers: a file can change
    auto it = known.constFind(path);
    if (it == known.constEnd()) {
        const Palette p = path.isEmpty() ? defaultPalette() : paletteFromImage(QImage(path));
        const QVariantMap colors{{QStringLiteral("main"), p.main}, {QStringLiteral("second"), p.second}, {QStringLiteral("dark"), p.dark},
                                 {QStringLiteral("light"), p.light}, {QStringLiteral("text"), p.text}, {QStringLiteral("tones"), p.tones}};
        if (!path.startsWith(QLatin1String(":/samples/")) || !QFile::exists(path))
            return colors;
        it = known.insert(path, colors);
    }
    return *it;
}

void MediaController::setPalette(const Palette &p)
{
    if (p.main == m_palette.main && p.second == m_palette.second && p.dark == m_palette.dark && p.tones == m_palette.tones)
        return;
    m_palette = p;
    emit paletteChanged();
}

void MediaController::updatePalette()
{
    const QString url = artUrl();
    if (url == m_paletteUrl)
        return;
    m_paletteUrl = url;
    if (m_artReply)
        m_artReply->abort();
    if (url.isEmpty()) {
        setPalette(defaultPalette());
        return;
    }
    const QUrl u(url);
    if (u.isLocalFile()) {
        computePaletteAsync(url, {}, u.toLocalFile());
    } else if (u.scheme() == QLatin1String("http") || u.scheme() == QLatin1String("https")) {
        if (!m_nam)
            m_nam = new QNetworkAccessManager(this);
        QNetworkRequest req(u);
        req.setTransferTimeout(8000);
        m_artReply = m_nam->get(req);
        // Album art is small: anything bigger than kMaxArtBytes is dropped as soon as that shows
        // (announced size, or what arrived so far), instead of being kept in memory to the end.
        // The read buffer stops the download right past the limit, whatever the network's speed.
        static constexpr qint64 kMaxArtBytes = 8 * 1024 * 1024;
        m_artReply->setReadBufferSize(kMaxArtBytes + 256 * 1024);
        connect(m_artReply, &QNetworkReply::metaDataChanged, this, [reply = m_artReply.data()] {
            if (reply->header(QNetworkRequest::ContentLengthHeader).toLongLong() > kMaxArtBytes)
                reply->abort();
        });
        connect(m_artReply, &QNetworkReply::readyRead, this, [reply = m_artReply.data()] {
            if (reply->bytesAvailable() > kMaxArtBytes)
                reply->abort();
        });
        connect(m_artReply, &QNetworkReply::finished, this, [this, url, reply = m_artReply.data()] {
            reply->deleteLater();
            if (reply->error() == QNetworkReply::NoError && url == m_paletteUrl)
                computePaletteAsync(url, reply->read(kMaxArtBytes), {});
        });
    }
}

void MediaController::computePaletteAsync(const QString &url, const QByteArray &data, const QString &path)
{
    QPromise<Palette> result;
    result.start();
    result.future().then(this, [this, url](const Palette &p) {
        if (url == m_paletteUrl)
            setPalette(p);
    });
    QThreadPool::globalInstance()->start([result = std::move(result), data, path]() mutable {
        QImage img;
        if (!path.isEmpty())
            img.load(path);
        else
            img.loadFromData(data);
        result.addResult(paletteFromImage(img));
        result.finish();
    });
}

// -----------------------------------------------------------------------------------------------
// System volume

double MediaController::systemVolume() const { return m_systemVolume->volume(); }
bool MediaController::systemMuted() const { return m_systemVolume->muted(); }
void MediaController::setSystemVolume(double v) { m_systemVolume->setVolume(v); }
void MediaController::changeSystemVolume(double delta) { m_systemVolume->changeVolume(delta); }
void MediaController::toggleMute() { m_systemVolume->toggleMute(); }
void MediaController::refreshSystemVolume() { m_systemVolume->refresh(); }

void MediaController::setWatchSystemVolume(bool on)
{
    if (on == m_watchVolume)
        return;
    m_watchVolume = on;
    emit watchSystemVolumeChanged();
    m_volumePoll.stop();
    m_systemVolume->listen(on);
    if (on) {
        m_systemVolume->refresh();
        m_appVolume->refresh();
        if (!m_systemVolume->listening())
            m_volumePoll.start();
    }
}

// -----------------------------------------------------------------------------------------------
// Source filter, per-app volume, liked songs

void MediaController::setFilterSources(bool on)
{
    if (on == m_filterSources)
        return;
    m_filterSources = on;
    QSettings().setValue(QStringLiteral("sources/filter"), on);
    releaseHolds();
    emit sourcesChanged();
    chooseActive();
    emit metadataChanged();
    emit statusChanged();
}

QVariantList MediaController::sources() const
{
    // Apps seen before plus the ones open now; what each would show right now.
    QHash<QString, QString> names = m_filter.seen();
    QHash<QString, bool> present, showing;
    for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
        const QString key = SourceFilter::appKey(it.key());
        if (!it->identity.isEmpty() && !isTab(it.key()))
            names.insert(key, it->identity);
        else if (!names.contains(key))
            names.insert(key, key);
        present[key] = true;
        showing[key] = showing.value(key) || allowed(it.key());
    }
    QStringList keys = names.keys();
    std::sort(keys.begin(), keys.end(), [&names](const QString &a, const QString &b) {
        return names.value(a).compare(names.value(b), Qt::CaseInsensitive) < 0;
    });
    QVariantList out;
    for (const auto &k : keys) {
        out << QVariantMap{
            {QStringLiteral("key"), k},
            {QStringLiteral("name"), names.value(k)},
            {QStringLiteral("rule"), SourceFilter::ruleName(m_filter.rule(k))},
            {QStringLiteral("defaultRule"), SourceFilter::ruleName(SourceFilter::defaultRule(k))},
            {QStringLiteral("present"), present.value(k)},
            {QStringLiteral("showing"), showing.value(k)},
        };
    }
    return out;
}

void MediaController::setSourceRule(const QString &appKey, const QString &rule)
{
    m_filter.setRule(appKey, SourceFilter::ruleFromName(rule, SourceFilter::defaultRule(appKey)));
    releaseHolds();
    emit sourcesChanged();
    chooseActive();
    emit metadataChanged();
    emit statusChanged();
}

void MediaController::retargetAppVolume()
{
    if (!m_appVolume)
        return;
    const Player *p = cur();
    if (!p || m_demoMode) {
        m_appVolume->setTarget({}, {}, 0);
        return;
    }
    m_appVolume->setTarget(SourceFilter::appKey(m_active), p->identity, backendFor(m_active) ? backendFor(m_active)->processId(m_active) : 0);
}

// A browser tab tells its site's own volume: the player's volume controls are that one (the
// site's slider moves with them), not the whole browser's sound.
bool MediaController::appVolumeAvailable() const
{
    return (cur() && cur()->flags.canVolume) || (m_appVolume && m_appVolume->available());
}

double MediaController::appVolume() const
{
    if (cur() && cur()->flags.canVolume)
        return cur()->flags.volume;
    return m_appVolume ? m_appVolume->volume() : 1.0;
}

bool MediaController::appMuted() const
{
    if (cur() && cur()->flags.canVolume)
        return cur()->flags.muted;
    return m_appVolume && m_appVolume->muted();
}

void MediaController::changeAppVolume(double delta)
{
    if (cur() && cur()->flags.canVolume)
        setAppVolume(appVolume() + delta);
    else if (m_watchVolume && m_appVolume->available())
        m_appVolume->setVolume(m_appVolume->volume() + delta);
    else
        m_appVolume->changeVolume(delta);
}

void MediaController::setAppVolume(double v)
{
    if (auto *b = cur() && cur()->flags.canVolume ? backendFor(m_active) : nullptr) {
        v = qBound(0.0, v, 1.0);
        PlayerFlags &f = m_players[m_active].flags;
        f.volume = v; // shown right away; the tab's report follows
        f.muted = false;
        b->setVolume(m_active, v);
        emit appVolumeChanged();
        return;
    }
    if (m_appVolume && m_appVolume->available())
        m_appVolume->setVolume(v);
    else
        setSystemVolume(v); // no stream found: fall back to the system volume
}

void MediaController::toggleAppMute()
{
    if (auto *b = cur() && cur()->flags.canVolume ? backendFor(m_active) : nullptr) {
        PlayerFlags &f = m_players[m_active].flags;
        f.muted = !f.muted;
        b->setMuted(m_active, f.muted);
        emit appVolumeChanged();
        return;
    }
    if (m_appVolume && m_appVolume->available())
        m_appVolume->toggleMute();
    else
        toggleMute();
}

int MediaController::sleepMinutes() const
{
    if (!m_sleep.isActive())
        return 0;
    return int((m_sleep.remainingTime() + 59'999) / 60'000);
}

void MediaController::setSleepTimer(int minutes)
{
    if (minutes <= 0) {
        m_sleep.stop();
        m_sleepMinute.stop();
        m_sleepTotal = 0;
        emit sleepChanged();
        return;
    }
    if (!m_sleep.isSingleShot()) {
        m_sleep.setSingleShot(true);
        connect(&m_sleep, &QTimer::timeout, this, [this] {
            // Time's up: pause whatever plays (only if it plays: never start it).
            if (playing())
                playPause();
            m_sleepMinute.stop();
            m_sleepTotal = 0;
            emit sleepChanged();
        });
        connect(&m_sleepMinute, &QTimer::timeout, this, &MediaController::sleepChanged);
    }
    m_sleepTotal = minutes;
    m_sleep.start(minutes * 60'000);
    m_sleepMinute.start(15'000);
    emit sleepChanged();
}

void MediaController::cycleSleepTimer()
{
    static const int steps[] = {15, 30, 60, 90};
    int next = 0;
    if (m_sleepTotal == 0)
        next = steps[0];
    for (int i = 0; i < 3; ++i) {
        if (m_sleepTotal == steps[i])
            next = steps[i + 1];
    }
    setSleepTimer(next);
}

QString MediaController::songText() const
{
    const QString t = title(), a = artist();
    return a.isEmpty() ? t : t.isEmpty() ? a : t + QStringLiteral(" — ") + a;
}

void MediaController::searchSong(const QString &site) const
{
    const QString q = QString::fromLatin1(QUrl::toPercentEncoding((title() + QLatin1Char(' ') + artist()).trimmed()));
    if (q.isEmpty())
        return;
    const QString url = site == QLatin1String("spotify") ? QStringLiteral("https://open.spotify.com/search/") + q
                      : site == QLatin1String("ytmusic") ? QStringLiteral("https://music.youtube.com/search?q=") + q
                                                         : QStringLiteral("https://www.youtube.com/results?search_query=") + q;
    QDesktopServices::openUrl(QUrl(url));
}

bool MediaController::liked() const
{
    const Player *p = cur();
    if (!p || m_demoMode)
        return false;
    // The site's own ♥ when the extension reads it: what the account really has.
    if (likesInApp())
        return p->flags.liked == 1;
    return m_liked->contains(p->shownTrack().title, p->shownTrack().artist);
}

QVariantList MediaController::likedSongs() const { return m_liked->list(); }

// The site did what the ♥ asked, or its song ended before it could tell: the list here follows.
void MediaController::keepLike(Player &player)
{
    const auto like = std::exchange(player.asked, std::nullopt);
    if (like && like->on != m_liked->contains(like->track.title, like->track.artist))
        m_liked->toggle(like->track, player.identity);
}

void MediaController::toggleLike()
{
    const Player *p = cur();
    if (!p || m_demoMode)
        return;
    const TrackInfo track = p->shownTrack();
    if (auto *b = likesInApp() ? backendFor(m_active) : nullptr) {
        // Liked on the site, with the account already signed in there; the list here follows,
        // so Liked songs keeps every song liked from the player, wherever it played.
        const bool want = p->flags.liked != 1;
        Player &player = m_players[m_active];
        player.asked = Player::Like{track, want, {}};
        player.asked->since.start();
        // Shown right away; the tab's next report confirms it (or takes it back).
        player.flags.liked = want ? 1 : 0;
        b->setLiked(m_active, want);
        emit likedChanged();
        return;
    }
    m_liked->toggle(track, p->identity);
}

void MediaController::removeLiked(int index) { m_liked->remove(index); }

QString MediaController::exportLiked(const QUrl &file) const { return m_liked->exportCsv(file); }
