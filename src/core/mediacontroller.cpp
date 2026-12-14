#include "mediacontroller.h"
#include "appvolume.h"
#include "likedsongs.h"
#include "systemvolume.h"

#include <QDateTime>
#include <QJSEngine>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSettings>
#include <QThreadPool>
#include <QUrl>
#include <algorithm>
#include <cmath>

MediaController *MediaController::s_instance = nullptr;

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
    m_filterSources = QSettings().value(QStringLiteral("sources/filter"), true).toBool();

    // Position is extrapolated locally; the player itself is only asked once per second.
    m_tick.setInterval(250);
    connect(&m_tick, &QTimer::timeout, this, &MediaController::positionChanged);
    m_poll.setInterval(1000);
    connect(&m_poll, &QTimer::timeout, this, [this] {
        if (m_backend && !m_active.isEmpty())
            m_backend->refreshPosition(m_active);
    });
    connect(this, &MediaController::metadataChanged, this, &MediaController::updatePalette);

    m_systemVolume = new SystemVolume(this);
    connect(m_systemVolume, &SystemVolume::changed, this, &MediaController::systemVolumeChanged);
    m_volumePoll.setInterval(2000);
    connect(&m_volumePoll, &QTimer::timeout, m_systemVolume, &SystemVolume::refresh);
    m_appVolume = new AppVolume(this);
    connect(m_appVolume, &AppVolume::changed, this, &MediaController::appVolumeChanged);
    connect(&m_volumePoll, &QTimer::timeout, m_appVolume, &AppVolume::refresh);
    m_liked = new LikedSongs(this);
    connect(m_liked, &LikedSongs::changed, this, &MediaController::likedChanged);
    connect(this, &MediaController::metadataChanged, this, &MediaController::likedChanged);

    m_backend = backend ? backend : createMediaBackend(this);
    if (m_backend && !m_backend->parent())
        m_backend->setParent(this);
    connectBackend();
}

MediaController::~MediaController()
{
    if (s_instance == this)
        s_instance = nullptr;
}

void MediaController::connectBackend()
{
    if (!m_backend)
        return;
    connect(m_backend, &MediaBackend::playerAdded, this, [this](const QString &id, const QString &identity) {
        Player &p = m_players[id];
        if (p.identity.isEmpty())
            p.identity = identity;
        m_filter.remember(SourceFilter::appKey(id), p.identity);
        emit playersChanged();
        emit sourcesChanged();
        chooseActive();
    });
    connect(m_backend, &MediaBackend::playerRemoved, this, [this](const QString &id) {
        if (m_players.remove(id)) {
            emit playersChanged();
            emit sourcesChanged();
            chooseActive();
        }
    });
    connect(m_backend, &MediaBackend::identityChanged, this, [this](const QString &id, const QString &identity) {
        auto it = m_players.find(id);
        if (it == m_players.end() || it->identity == identity)
            return;
        it->identity = identity;
        m_filter.remember(SourceFilter::appKey(id), identity);
        emit playersChanged();
        emit sourcesChanged();
        if (id == m_active) {
            emit activePlayerChanged();
            retargetAppVolume();
        }
    });
    connect(m_backend, &MediaBackend::trackChanged, this, [this](const QString &id, const TrackInfo &track) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        const bool newTrack = it->track.trackId != track.trackId || it->track.title != track.title || it->track.artist != track.artist;
        it->track = track;
        if (newTrack) {
            // A new song: the old position is meaningless until the player tells us otherwise.
            it->positionMs = 0;
            it->positionClock.restart();
            if (m_backend)
                m_backend->refreshPosition(id);
        }
        const QString before = m_active;
        chooseActive(); // a browser tab switching from a song to a video may stop being allowed
        if (id == m_active && before == m_active && !m_demoMode) {
            emit metadataChanged();
            emit positionChanged();
        }
    });
    connect(m_backend, &MediaBackend::statusChanged, this, [this](const QString &id, const QString &status) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        if (it->status == status)
            return;
        // Freeze the extrapolated position at the moment the status changes.
        if (it->status == QLatin1String("Playing") && it->positionClock.isValid())
            it->positionMs += qint64(it->positionClock.elapsed() * it->flags.rate);
        it->positionClock.restart();
        it->status = status;
        if (status == QLatin1String("Playing"))
            it->lastPlayingAt = QDateTime::currentMSecsSinceEpoch();
        const QString before = m_active;
        chooseActive();
        if (id == m_active && before == m_active && !m_demoMode) {
            emit statusChanged();
            emit positionChanged();
        }
    });
    connect(m_backend, &MediaBackend::positionChanged, this, [this](const QString &id, qint64 ms) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        it->positionMs = qMax<qint64>(0, ms);
        it->positionClock.restart();
        if (id == m_active && !m_demoMode)
            emit positionChanged();
    });
    connect(m_backend, &MediaBackend::flagsChanged, this, [this](const QString &id, const PlayerFlags &flags) {
        auto it = m_players.find(id);
        if (it == m_players.end())
            return;
        it->flags = flags;
        if (id == m_active && !m_demoMode)
            emit statusChanged();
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

void MediaController::setPreferredPlayer(const QString &id)
{
    if (m_preferred == id)
        return;
    m_preferred = id;
    QSettings().setValue(QStringLiteral("media/preferred"), id);
    emit preferredPlayerChanged();
    chooseActive();
}

void MediaController::setDemoMode(bool on)
{
    if (on == m_demoMode)
        return;
    m_demoMode = on;
    emit demoModeChanged();
    emit playersChanged();
    emit activePlayerChanged();
    emit metadataChanged();
    emit statusChanged();
    emit positionChanged();
}

QString MediaController::title() const { return cur() ? cur()->track.title : QString(); }
QString MediaController::artist() const { return cur() ? cur()->track.artist : QString(); }
QString MediaController::album() const { return cur() ? cur()->track.album : QString(); }
QString MediaController::artUrl() const { return cur() ? cur()->track.artUrl : QString(); }
qint64 MediaController::length() const { return cur() ? cur()->track.lengthMs : 0; }

qint64 MediaController::position() const
{
    const auto *p = cur();
    if (!p)
        return 0;
    qint64 ms = p->positionMs;
    if (p->status == QLatin1String("Playing") && p->positionClock.isValid())
        ms += qint64(p->positionClock.elapsed() * p->flags.rate);
    const qint64 len = p->track.lengthMs;
    return len > 0 ? qBound<qint64>(0, ms, len) : qMax<qint64>(0, ms);
}

bool MediaController::playing() const { return cur() && cur()->status == QLatin1String("Playing"); }
bool MediaController::shuffle() const { return cur() && cur()->flags.shuffle; }
QString MediaController::loopStatus() const { return cur() ? cur()->flags.loop : QStringLiteral("None"); }
double MediaController::volume() const { return cur() ? cur()->flags.volume : 1.0; }
bool MediaController::canSeek() const { return cur() && cur()->flags.canSeek; }

void MediaController::playPause()
{
    if (m_backend && cur())
        m_backend->playPause(m_active);
}

void MediaController::next()
{
    if (m_backend && cur())
        m_backend->next(m_active);
}

void MediaController::previous()
{
    if (m_backend && cur())
        m_backend->previous(m_active);
}

void MediaController::seek(qint64 ms)
{
    if (!m_backend || !cur())
        return;
    Player &p = m_players[m_active];
    ms = p.track.lengthMs > 0 ? qBound<qint64>(0, ms, p.track.lengthMs) : qMax<qint64>(0, ms);
    m_backend->seek(m_active, ms, position(), p.track.trackId);
    p.positionMs = ms;
    p.positionClock.restart();
    emit positionChanged();
}

void MediaController::seekBy(qint64 deltaMs) { seek(position() + deltaMs); }

void MediaController::toggleShuffle()
{
    if (m_backend && cur())
        m_backend->setShuffle(m_active, !shuffle());
}

void MediaController::cycleLoop()
{
    if (!m_backend || !cur())
        return;
    const auto l = loopStatus();
    m_backend->setLoop(m_active, l == QLatin1String("None") ? QStringLiteral("Playlist")
                               : l == QLatin1String("Playlist") ? QStringLiteral("Track") : QStringLiteral("None"));
}

void MediaController::setVolume(double v)
{
    if (m_backend && cur())
        m_backend->setVolume(m_active, qBound(0.0, v, 1.0));
}

void MediaController::raise()
{
    if (m_backend && cur())
        m_backend->raise(m_active);
}

bool MediaController::allowed(const QString &id) const
{
    const auto it = m_players.constFind(id);
    if (it == m_players.cend())
        return false;
    return !m_filterSources || m_filter.allows(id, it->track);
}

void MediaController::chooseActive()
{
    QString pick;
    if (!m_preferred.isEmpty() && m_players.contains(m_preferred) && allowed(m_preferred)) {
        pick = m_preferred;
    } else {
        // Playing > paused > stopped; ties go to whoever played most recently. Filtered-out
        // sources (a video in a browser, an app you blocked) are ignored altogether.
        qint64 best = -1;
        for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
            if (!allowed(it.key()))
                continue;
            const int tier = it->status == QLatin1String("Playing") ? 2 : it->status == QLatin1String("Paused") ? 1 : 0;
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
    return {QColor(0xff8fc7), QColor(0xb07cff), QColor(0x1d1a2b), QColor(0xfff0f8), QColor(Qt::white)};
}

MediaController::Palette MediaController::paletteFromImage(const QImage &source)
{
    if (source.isNull())
        return defaultPalette();
    const QImage img = source.scaled(48, 48, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32);

    // Bucket pixels by hue/saturation/value and score them: frequent AND vivid colors win.
    struct Bucket {
        double r = 0, g = 0, b = 0, s = 0, v = 0;
        int n = 0;
    };
    QHash<int, Bucket> buckets;
    double sumR = 0, sumG = 0, sumB = 0, maxSat = 0;
    int counted = 0;
    for (int y = 0; y < img.height(); ++y) {
        const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        for (int x = 0; x < img.width(); ++x) {
            const QRgb px = line[x];
            if (qAlpha(px) < 128)
                continue;
            const QColor c(px);
            const double h = std::max(0.0, double(c.hsvHueF())), s = c.hsvSaturationF(), v = c.valueF();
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
            if (dh > 0.11 && c.hsvSaturationF() > 0.15) {
                p.second = c;
                break;
            }
        }
        if (!p.second.isValid())
            p.second = QColor::fromHsvF(float(std::fmod(h0 + 0.08, 1.0)), p.main.hsvSaturationF(), std::min(1.0f, p.main.valueF() * 1.15f));
    }
    auto lift = [](QColor c) { // accent colors must stand out on dark backgrounds
        if (c.valueF() < 0.45f)
            c = QColor::fromHsvF(std::max(0.0f, c.hsvHueF()), c.hsvSaturationF(), 0.62f);
        return c;
    };
    p.main = lift(p.main);
    p.second = lift(p.second);
    const float h = std::max(0.0f, p.main.hsvHueF());
    p.dark = QColor::fromHsvF(h, std::min(0.6f, p.main.hsvSaturationF()), 0.14f);
    p.light = QColor::fromHsvF(h, std::min(0.22f, p.main.hsvSaturationF()), 0.97f);
    const double lum = 0.2126 * p.main.redF() + 0.7152 * p.main.greenF() + 0.0722 * p.main.blueF();
    p.text = lum > 0.6 ? QColor(0x15, 0x13, 0x1b) : QColor(Qt::white);
    return p;
}

void MediaController::setPalette(const Palette &p)
{
    if (p.main == m_palette.main && p.second == m_palette.second && p.dark == m_palette.dark)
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
        connect(m_artReply, &QNetworkReply::finished, this, [this, url, reply = m_artReply.data()] {
            reply->deleteLater();
            if (reply->error() == QNetworkReply::NoError && url == m_paletteUrl)
                computePaletteAsync(url, reply->read(8 * 1024 * 1024), {});
        });
    }
}

void MediaController::computePaletteAsync(const QString &url, const QByteArray &data, const QString &path)
{
    QPointer<MediaController> self(this);
    QThreadPool::globalInstance()->start([self, url, data, path] {
        QImage img;
        if (!path.isEmpty())
            img.load(path);
        else
            img.loadFromData(data);
        const Palette p = paletteFromImage(img);
        if (!self)
            return;
        QMetaObject::invokeMethod(self.data(), [self, url, p] {
            if (self && url == self->m_paletteUrl)
                self->setPalette(p);
        }, Qt::QueuedConnection);
    });
}

// -----------------------------------------------------------------------------------------------
// System volume

double MediaController::systemVolume() const { return m_systemVolume->volume(); }
bool MediaController::systemMuted() const { return m_systemVolume->muted(); }
void MediaController::setSystemVolume(double v) { m_systemVolume->setVolume(v); }
void MediaController::toggleMute() { m_systemVolume->toggleMute(); }
void MediaController::refreshSystemVolume() { m_systemVolume->refresh(); }

void MediaController::setWatchSystemVolume(bool on)
{
    if (on == m_watchVolume)
        return;
    m_watchVolume = on;
    emit watchSystemVolumeChanged();
    if (on) {
        m_systemVolume->refresh();
        m_appVolume->refresh();
        m_volumePoll.start();
    } else {
        m_volumePoll.stop();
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
    emit sourcesChanged();
    chooseActive();
}

QVariantList MediaController::sources() const
{
    // Apps seen before plus the ones open now; what each would show right now.
    QHash<QString, QString> names = m_filter.seen();
    QHash<QString, bool> present, showing;
    for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
        const QString key = SourceFilter::appKey(it.key());
        if (!it->identity.isEmpty())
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
    emit sourcesChanged();
    chooseActive();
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
    m_appVolume->setTarget(SourceFilter::appKey(m_active), p->identity, m_backend ? m_backend->processId(m_active) : 0);
}

bool MediaController::appVolumeAvailable() const { return m_appVolume && m_appVolume->available(); }
double MediaController::appVolume() const { return m_appVolume ? m_appVolume->volume() : 1.0; }
bool MediaController::appMuted() const { return m_appVolume && m_appVolume->muted(); }

void MediaController::setAppVolume(double v)
{
    if (m_appVolume && m_appVolume->available())
        m_appVolume->setVolume(v);
    else
        setSystemVolume(v); // no stream found: fall back to the system volume
}

void MediaController::toggleAppMute()
{
    if (m_appVolume && m_appVolume->available())
        m_appVolume->toggleMute();
    else
        toggleMute();
}

bool MediaController::liked() const
{
    const Player *p = cur();
    return p && !m_demoMode && m_liked->contains(p->track.title, p->track.artist);
}

QVariantList MediaController::likedSongs() const { return m_liked->list(); }

void MediaController::toggleLike()
{
    if (const Player *p = cur(); p && !m_demoMode)
        m_liked->toggle(p->track, p->identity);
}

void MediaController::removeLiked(int index) { m_liked->remove(index); }

QString MediaController::exportLiked(const QUrl &file) const { return m_liked->exportCsv(file); }
