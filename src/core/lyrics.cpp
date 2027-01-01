#include "lyrics.h"
#include "appinfo.h"
#include "mediacontroller.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QUrlQuery>
#include <algorithm>
#include <cmath>

namespace {
// Lines show up a moment before they are sung: reading takes a moment too.
constexpr qint64 kLeadMs = 250;
// "Not found" is remembered for a week (LRCLIB keeps growing); a broken answer is never cached.
constexpr int kNotFoundDays = 7;
// Lyrics nobody asked for in half a year leave the cache.
constexpr int kForgetDays = 180;
constexpr qint64 kMaxAnswerBytes = 2 * 1024 * 1024;
// No song has more than this. Lyrics come from strangers: a megabyte of repeated time stamps on
// one line would be copied once per stamp.
constexpr qsizetype kMaxLines = 3000;
constexpr qsizetype kMaxLineChars = 2000;
constexpr qint64 kMaxLrcOffsetMs = 24 * 60 * 60 * 1000;
// The lyrics timing setting goes up to two seconds either way; a song's own correction to ten.
constexpr int kMaxOffsetMs = 2000;
constexpr int kMaxSongOffsetMs = 10000;
// A line timed by its neighbours alone: longer than this, and something else (a solo, a breath)
// fills the end of it.
constexpr qint64 kTrustSpanMs = 6000;
// After an estimated end, a break only shows once the line has had a second more.
constexpr qint64 kGapGraceMs = 1000;
const QString kExts[] = {QStringLiteral(".lrc"), QStringLiteral(".txt"), QStringLiteral(".instrumental"), QStringLiteral(".none")};
} // namespace

Lyrics *Lyrics::s_instance = nullptr;

Lyrics *Lyrics::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new Lyrics(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

Lyrics::Lyrics(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    m_online = QSettings().value(QStringLiteral("lyrics/online"), false).toBool();
    m_globalOffset = std::clamp(QSettings().value(QStringLiteral("lyrics/offset"), 0).toInt(), -kMaxOffsetMs, kMaxOffsetMs);
    m_cacheDir = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/necos-miniplayer/lyrics");
    const QDateTime old = QDateTime::currentDateTime().addDays(-kForgetDays);
    static const QRegularExpression ours(QStringLiteral("^[a-f0-9]{24}\\."));
    for (const auto &fi : QDir(m_cacheDir).entryInfoList(QDir::Files)) {
        if (fi.lastModified() < old && ours.match(fi.fileName()).hasMatch())
            QFile::remove(fi.filePath());
    }
    if (m_online)
        m_status = QStringLiteral("idle");

    // Song changes come in bursts (title, then album, then length): wait for them to settle.
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(600);
    connect(&m_debounce, &QTimer::timeout, this, [this] {
        if (auto *media = MediaController::instance())
            lookUp(media->available() ? media->title() : QString(), media->artist(), media->album(), media->length());
    });
    if (auto *media = MediaController::instance()) {
        connect(media, &MediaController::metadataChanged, this, &Lyrics::follow);
        connect(media, &MediaController::activePlayerChanged, this, &Lyrics::follow);
        connect(media, &MediaController::positionChanged, this, [this, media] { updatePosition(media->position()); });
    }
}

Lyrics::~Lyrics()
{
    cancel();
    if (s_instance == this)
        s_instance = nullptr;
}

// Drops the question in flight (its answer would be for another song).
void Lyrics::cancel()
{
    if (QNetworkReply *r = m_reply.data()) {
        m_reply = nullptr;
        r->abort();
    }
}

void Lyrics::setOnline(bool on)
{
    if (on == m_online)
        return;
    m_online = on;
    QSettings().setValue(QStringLiteral("lyrics/online"), on);
    emit onlineChanged();
    m_key.clear();
    if (!on) {
        m_debounce.stop();
        cancel();
        setLyrics({}, {});
        setStatus(QStringLiteral("off"));
        return;
    }
    setStatus(QStringLiteral("idle"));
    follow();
}

void Lyrics::setActive(bool on)
{
    if (on == m_active)
        return;
    m_active = on;
    emit activeChanged();
    if (on)
        follow();
    else if (m_debounce.isActive()) { // no question for lyrics nobody will see
        m_debounce.stop();
        setStatus(QStringLiteral("idle"));
    }
}

void Lyrics::follow()
{
    if (!m_online || m_passive)
        return;
    // The menu can still change the timing while the lyrics are hidden.
    if (auto *media = MediaController::instance()) {
        if (!media->available()) { // (also while the next question waits: the old key is already gone then)
            m_debounce.stop();
            clear(QStringLiteral("idle"));
            return;
        }
        // With another song on, the layout of the player waits for its answer instead of flashing "no
        // lyrics" (between two songs the title is empty for a moment: that waits too).
        if (!m_key.isEmpty() && cacheKey(media->title(), media->artist(), media->album(), media->length()) != m_key)
            clear(m_active ? QStringLiteral("loading") : QStringLiteral("idle"));
    }
    if (m_active)
        m_debounce.start();
}

void Lyrics::setPassive()
{
    m_passive = true;
    m_debounce.stop();
    cancel();
}

QStringList Lyrics::lines() const
{
    QStringList out;
    out.reserve(m_lines.size());
    for (const auto &l : m_lines)
        out << l.text;
    return out;
}

qint64 Lyrics::lineStart() const { return m_index >= 0 && m_index < m_lines.size() ? m_lines.at(m_index).ms : 0; }

qint64 Lyrics::lineEnd() const
{
    if (m_index + 1 >= 0 && m_index + 1 < m_lines.size())
        return m_lines.at(m_index + 1).ms;
    return m_length > 0 ? m_length : lineStart() + 5000;
}

void Lyrics::setGlobalOffset(int ms)
{
    ms = std::clamp(ms, -kMaxOffsetMs, kMaxOffsetMs);
    if (ms == m_globalOffset)
        return;
    m_globalOffset = ms;
    QSettings().setValue(QStringLiteral("lyrics/offset"), ms);
    emit offsetChanged();
    updatePosition(m_position);
}

void Lyrics::loadSongOffset()
{
    const int ms = m_key.isEmpty() ? 0 : std::clamp(QSettings().value(QStringLiteral("lyrics/offsets/") + m_key, 0).toInt(), -kMaxSongOffsetMs, kMaxSongOffsetMs);
    if (ms == m_songOffset)
        return;
    m_songOffset = ms;
    emit offsetChanged();
}

void Lyrics::adjustSongOffset(int deltaMs)
{
    if (m_key.isEmpty())
        return;
    const int ms = std::clamp(m_songOffset + deltaMs, -kMaxSongOffsetMs, kMaxSongOffsetMs);
    if (ms == m_songOffset)
        return;
    m_songOffset = ms;
    if (ms == 0)
        QSettings().remove(QStringLiteral("lyrics/offsets/") + m_key);
    else
        QSettings().setValue(QStringLiteral("lyrics/offsets/") + m_key, ms);
    emit offsetChanged();
    updatePosition(m_position);
}

void Lyrics::resetSongOffset() { adjustSongOffset(-m_songOffset); }

void Lyrics::searchAgain()
{
    if (m_key.isEmpty() || m_title.isEmpty() || !m_online || m_passive)
        return;
    for (const auto &ext : kExts)
        QFile::remove(m_cacheDir + QLatin1Char('/') + m_key + ext);
    const QString title = m_title, artist = m_artist, album = m_album;
    const qint64 length = m_length;
    cancel();
    m_key.clear();
    lookUp(title, artist, album, length);
}

void Lyrics::setStatus(const QString &s)
{
    // Every search, in the cache or on the net, ends here with its answer.
    const bool words = std::any_of(m_lines.cbegin(), m_lines.cend(), [](const Line &l) { return !l.text.trimmed().isEmpty(); });
    if (s != QLatin1String("loading") && words != m_found) {
        m_found = words;
        emit foundChanged();
    }
    if (s == m_status)
        return;
    m_status = s;
    emit statusChanged();
}

void Lyrics::setLyrics(const QString &kind, const QString &text)
{
    m_lines = kind == QLatin1String("synced") ? parseLrc(text) : QList<Line>();
    if (kind == QLatin1String("plain")) { // kept as lines, but without timing nothing follows them
        for (const auto &l : text.split(QLatin1Char('\n')))
        {
            if (m_lines.size() >= kMaxLines)
                break;
            Line line;
            line.ms = -1;
            line.text = l.trimmed().left(kMaxLineChars);
            m_lines.append(line);
        }
    }
    m_timeline = kind == QLatin1String("synced") ? toVariant(buildTimeline(m_lines, m_length)) : QVariantList();
    if (kind == QLatin1String("plain")) {
        for (const auto &l : std::as_const(m_lines))
            m_timeline.append(QVariantMap{{QStringLiteral("start"), -1}, {QStringLiteral("end"), -1}, {QStringLiteral("sweepEnd"), -1},
                                          {QStringLiteral("text"), l.text}, {QStringLiteral("words"), QVariantList()},
                                          {QStringLiteral("gap"), false}, {QStringLiteral("estimated"), true}});
    }
    m_index = -1;
    emit linesChanged();
    emit lineChanged();
    if (!kind.isEmpty())
        setStatus(kind == QLatin1String("synced") && m_lines.isEmpty() ? QStringLiteral("notfound") : kind);
    if (kind == QLatin1String("synced") && MediaController::instance())
        updatePosition(MediaController::instance()->position());
}

void Lyrics::updatePosition(qint64 ms)
{
    m_position = ms;
    if (!synced())
        return;
    const int i = lineAt(m_lines, ms - offset() + kLeadMs);
    if (i == m_index)
        return;
    m_index = i;
    emit lineChanged();
}

void Lyrics::clear(const QString &status)
{
    cancel();
    m_key.clear();
    loadSongOffset();
    m_title.clear();
    m_artist.clear();
    m_album.clear();
    m_length = 0;
    setLyrics({}, {});
    setStatus(status);
}

void Lyrics::lookUp(const QString &title, const QString &artist, const QString &album, qint64 lengthMs)
{
    if (!m_online || m_passive)
        return;
    if (title.trimmed().isEmpty()) {
        clear(QStringLiteral("idle"));
        return;
    }
    const QString key = cacheKey(title, artist, album, lengthMs);
    if (key == m_key && m_status != QLatin1String("error"))
        return;
    cancel();
    m_key = key;
    loadSongOffset();
    m_title = title.trimmed();
    m_artist = artist.trimmed();
    m_album = album.trimmed();
    m_length = lengthMs;
    setLyrics({}, {});

    const QString base = m_cacheDir + QLatin1Char('/') + key;
    auto read = [](const QString &path) {
        QFile f(path);
        return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
    };
    auto touch = [](const QString &path) { // still in use: the cleanup leaves it alone
        QFile f(path);
        if (f.open(QIODevice::Append))
            f.setFileTime(QDateTime::currentDateTime(), QFileDevice::FileModificationTime);
    };
    if (QFile::exists(base + QStringLiteral(".lrc"))) {
        touch(base + QStringLiteral(".lrc"));
        setLyrics(QStringLiteral("synced"), read(base + QStringLiteral(".lrc")));
        return;
    }
    if (QFile::exists(base + QStringLiteral(".txt"))) {
        touch(base + QStringLiteral(".txt"));
        setLyrics(QStringLiteral("plain"), read(base + QStringLiteral(".txt")));
        return;
    }
    if (QFile::exists(base + QStringLiteral(".instrumental"))) {
        setLyrics(QStringLiteral("instrumental"), {});
        return;
    }
    const QFileInfo none(base + QStringLiteral(".none"));
    const auto now = QDateTime::currentDateTimeUtc();
    if (none.exists() && none.lastModified() <= now && none.lastModified() > now.addDays(-kNotFoundDays)) {
        setStatus(QStringLiteral("notfound"));
        return;
    }
    setStatus(QStringLiteral("loading"));
    fetch(lengthMs <= 0); // /api/get needs the length: without it, search
}

void Lyrics::fetch(bool search)
{
    QUrlQuery q;
    q.addQueryItem(QStringLiteral("track_name"), m_title);
    q.addQueryItem(QStringLiteral("artist_name"), m_artist);
    if (!search) {
        q.addQueryItem(QStringLiteral("album_name"), m_album);
        q.addQueryItem(QStringLiteral("duration"), QString::number(qRound64(m_length / 1000.0)));
    }
    QUrl url(m_api + (search ? QStringLiteral("/api/search") : QStringLiteral("/api/get")));
    url.setQuery(q);
    if (!m_nam)
        m_nam = new QNetworkAccessManager(this);
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::UserAgentHeader, AppInfo::userAgent());
    req.setTransferTimeout(10000);
    m_reply = m_nam->get(req);
    m_reply->setReadBufferSize(kMaxAnswerBytes + 1024);
    connect(m_reply, &QNetworkReply::readyRead, this, [reply = m_reply.data()] {
        if (reply->bytesAvailable() > kMaxAnswerBytes)
            reply->abort();
    });
    connect(m_reply, &QNetworkReply::finished, this, [this, search, reply = m_reply.data()] { finished(reply, search); });
}

void Lyrics::finished(QNetworkReply *reply, bool search)
{
    reply->deleteLater();
    if (reply != m_reply) // replaced by a newer song (or aborted)
        return;
    m_reply = nullptr;
    const int http = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    if (http == 404 && !search) { // not under this exact name/length: search for it
        fetch(true);
        return;
    }
    if (reply->error() != QNetworkReply::NoError && http != 404) {
        setStatus(QStringLiteral("error"));
        return;
    }
    QString kind;
    const QByteArray data = http == 404 ? QByteArray() : reply->read(kMaxAnswerBytes);
    const QString text = pickFromApi(data, m_length, &kind);
    if (search && http != 404 && kind.isEmpty() && !QJsonDocument::fromJson(data).isArray()) {
        setStatus(QStringLiteral("error")); // a broken reply isn't a week-long miss
        return;
    }
    if (kind.isEmpty() && !search) {
        fetch(true);
        return;
    }
    if (kind == QLatin1String("synced"))
        store(QStringLiteral(".lrc"), text);
    else if (kind == QLatin1String("plain"))
        store(QStringLiteral(".txt"), text);
    else if (kind == QLatin1String("instrumental"))
        store(QStringLiteral(".instrumental"), {});
    else
        store(QStringLiteral(".none"), {});
    if (kind.isEmpty())
        setStatus(QStringLiteral("notfound"));
    else
        setLyrics(kind, text);
}

void Lyrics::store(const QString &ext, const QString &text)
{
    QDir().mkpath(m_cacheDir);
    QSaveFile f(m_cacheDir + QLatin1Char('/') + m_key + ext);
    if (f.open(QIODevice::WriteOnly)) {
        f.write(text.toUtf8());
        f.commit();
    }
}

QString Lyrics::cacheKey(const QString &title, const QString &artist, const QString &album, qint64 lengthMs)
{
    const QString id = QStringList{title.trimmed().toCaseFolded(), artist.trimmed().toCaseFolded(), album.trimmed().toCaseFolded(),
                                   QString::number(qRound64(lengthMs / 1000.0))}.join(QChar(0x1f));
    return QString::fromLatin1(QCryptographicHash::hash(id.toUtf8(), QCryptographicHash::Sha1).toHex().left(24));
}

namespace {
qint64 stampMs(const QString &min, const QString &sec, const QString &frac)
{
    const qint64 fracMs = frac.isEmpty() ? 0 : qRound64(QStringLiteral("0.%1").arg(frac).toDouble() * 1000);
    return min.toLongLong() * 60000 + sec.toLongLong() * 1000 + fracMs;
}

// The text of a line with its word stamps taken out, spaces tidied up, and where each stamped
// piece ended up in it. Both enhanced forms: "[t]<t>one <t>two <t>" and "[t]one <t>two".
void splitWords(QStringView rest, qint64 lineMs, Lyrics::Line &line)
{
    static const QRegularExpression wordStamp(QStringLiteral("<(\\d{1,3}):(\\d{1,2})(?:[.:](\\d{1,3}))?>"));
    struct Piece {
        qint64 t;
        QString s;
    };
    QList<Piece> pieces;
    qint64 t = -1; // text before the first stamp starts with the line
    qsizetype at = 0;
    bool stamped = false;
    for (auto it = wordStamp.globalMatchView(rest); it.hasNext();) {
        const auto m = it.next();
        pieces.append({t, rest.mid(at, m.capturedStart() - at).toString()});
        t = stampMs(m.captured(1), m.captured(2), m.captured(3));
        at = m.capturedEnd();
        stamped = true;
    }
    pieces.append({t, rest.mid(at).toString()});

    QString text;
    for (const auto &p : std::as_const(pieces)) {
        QString chunk = p.s;
        chunk.replace(QRegularExpression(QStringLiteral("\\s+")), QStringLiteral(" "));
        if (chunk.startsWith(QLatin1Char(' ')) && (text.isEmpty() || text.endsWith(QLatin1Char(' '))))
            chunk.remove(0, 1);
        const QString word = chunk.trimmed();
        if (stamped) {
            if (word.isEmpty()) {
                // A stamp with nothing after it closes the piece before it.
                if (p.t >= 0 && !line.words.isEmpty() && line.words.last().end < 0)
                    line.words.last().end = p.t;
                if (p.t >= 0 && &p == &pieces.last())
                    line.endMs = p.t;
            } else {
                Lyrics::Word w;
                w.start = p.t >= 0 ? p.t : lineMs;
                w.charStart = int(text.size() + chunk.indexOf(word));
                w.charLen = int(word.size());
                line.words.append(w);
            }
        }
        text += chunk;
    }
    while (text.endsWith(QLatin1Char(' ')))
        text.chop(1);
    line.text = text;
    // Times go forward inside a line, or the stamps are not worth trusting.
    for (qsizetype i = 1; i < line.words.size(); ++i) {
        if (line.words[i].start < line.words[i - 1].start) {
            line.words.clear();
            line.endMs = -1;
            break;
        }
    }
}
} // namespace

QList<Lyrics::Line> Lyrics::parseLrc(const QString &lrc)
{
    static const QRegularExpression stamp(QStringLiteral("^\\[(\\d{1,3}):(\\d{1,2})(?:[.:](\\d{1,3}))?\\]"));
    static const QRegularExpression offsetTag(QStringLiteral("^\\[offset:\\s*([+-]?\\d+)\\s*\\]"), QRegularExpression::CaseInsensitiveOption);
    const QStringList rows = lrc.split(QLatin1Char('\n'));
    // [offset:] counts for the whole file, wherever it is.
    qint64 offset = 0;
    for (const auto &raw : rows) {
        if (const auto m = offsetTag.match(raw.trimmed()); m.hasMatch())
            offset = std::clamp(m.captured(1).toLongLong(), -kMaxLrcOffsetMs, kMaxLrcOffsetMs);
    }
    QList<Line> out;
    for (QString raw : rows) {
        if (out.size() >= kMaxLines)
            break;
        raw = raw.trimmed().left(kMaxLineChars);
        QList<qint64> times;
        QStringView rest(raw);
        for (auto m = stamp.matchView(rest); m.hasMatch(); m = stamp.matchView(rest)) {
            times << stampMs(m.captured(1), m.captured(2), m.captured(3));
            rest = rest.mid(m.capturedLength());
        }
        if (times.isEmpty()) // [ar:…], [ti:…], [offset:…], comments, junk
            continue;
        for (const qint64 t : std::as_const(times)) {
            if (out.size() >= kMaxLines)
                break;
            Line line;
            line.ms = std::max<qint64>(0, t - offset); // [offset:+N] shows the lines N ms sooner
            // A line with several stamps ([00:10][01:10]chorus) has word times for the first one
            // written: the others are the same words, later.
            splitWords(rest, times.first(), line);
            const qint64 shift = t - times.first() - offset;
            for (auto &w : line.words) {
                w.start = std::max<qint64>(0, w.start + shift);
                if (w.end >= 0)
                    w.end = std::max<qint64>(0, w.end + shift);
            }
            if (line.endMs >= 0)
                line.endMs = std::max<qint64>(0, line.endMs + shift);
            out.append(line);
        }
    }
    std::stable_sort(out.begin(), out.end(), [](const Line &a, const Line &b) { return a.ms < b.ms; });
    return out;
}

qint64 Lyrics::estimateMs(const QString &text)
{
    qint64 letters = 0;
    for (const QChar c : text)
        letters += c.isLetterOrNumber() ? 1 : 0;
    return std::clamp<qint64>(letters * 90, 1500, 7000);
}

QList<Lyrics::Entry> Lyrics::buildTimeline(const QList<Line> &lines, qint64 lengthMs, qint64 gapMinMs)
{
    QList<Entry> out;
    // The sung lines, and for each the end an empty line ("[01:02.00]" alone) gives it.
    QList<qsizetype> sung;
    for (qsizetype i = 0; i < lines.size(); ++i) {
        if (!lines.at(i).text.isEmpty())
            sung << i;
    }
    if (sung.isEmpty())
        return out;
    auto gapItem = [](qint64 start, qint64 end) {
        Entry g;
        g.start = start;
        g.end = end;
        g.sweepEnd = std::max(start, end - 400); // the dots are full a moment before the line
        g.gap = true;
        return g;
    };
    const qint64 first = lines.at(sung.first()).ms;
    if (first >= gapMinMs)
        out.append(gapItem(0, first));
    for (qsizetype k = 0; k < sung.size(); ++k) {
        const Line &l = lines.at(sung.at(k));
        const bool last = k + 1 >= sung.size();
        const qint64 est = estimateMs(l.text);
        qint64 next = last ? (lengthMs > l.ms ? lengthMs : l.ms + est) : lines.at(sung.at(k + 1)).ms;
        next = std::max(next, l.ms);
        // An explicit end: the closing word stamp, or an empty line right after it.
        qint64 explicitEnd = l.endMs >= l.ms ? std::min(l.endMs, next) : -1;
        if (explicitEnd < 0 && sung.at(k) + 1 < lines.size()) {
            const Line &after = lines.at(sung.at(k) + 1);
            if (after.text.isEmpty() && after.ms > l.ms && after.ms < next)
                explicitEnd = after.ms;
        }
        Entry e;
        e.start = l.ms;
        e.text = l.text;
        e.estimated = l.words.isEmpty();
        e.words = l.words;
        if (explicitEnd >= 0) {
            e.sweepEnd = explicitEnd;
        } else if (!e.words.isEmpty()) {
            // The last word is held until the next line when that comes soon; otherwise it gets
            // about as long as its letters take.
            const Word &w = e.words.last();
            const qint64 own = w.start + std::clamp<qint64>(qint64(w.charLen) * 90, 300, 2000);
            e.sweepEnd = next - w.start <= 2500 ? next : std::min(next, own);
        } else if (last) {
            e.sweepEnd = l.ms + std::min(est, next - l.ms);
        } else {
            e.sweepEnd = next - l.ms <= kTrustSpanMs ? next : l.ms + std::min(est, next - l.ms);
        }
        e.sweepEnd = std::max(e.sweepEnd, e.start);
        // Each word ends where the next starts (or at its own closing stamp), the last one with
        // the line.
        for (qsizetype w = 0; w < e.words.size(); ++w) {
            Word &word = e.words[w];
            word.start = std::clamp(word.start, e.start, e.sweepEnd);
            const qint64 nextStart = w + 1 < e.words.size() ? e.words.at(w + 1).start : e.sweepEnd;
            word.end = word.end >= word.start ? std::min(word.end, nextStart) : nextStart;
            word.end = std::clamp(word.end, word.start, e.sweepEnd);
        }
        // A long break before the next line gets its own item.
        const qint64 gapStart = explicitEnd >= 0 ? explicitEnd : e.sweepEnd < next ? e.sweepEnd + kGapGraceMs : next;
        const bool gap = !last && next - gapStart >= gapMinMs;
        e.end = gap ? gapStart : next;
        out.append(e);
        if (gap)
            out.append(gapItem(gapStart, next));
    }
    return out;
}

QVariantList Lyrics::toVariant(const QList<Entry> &entries)
{
    QVariantList out;
    out.reserve(entries.size());
    for (const auto &e : entries) {
        QVariantList words;
        for (const auto &w : e.words)
            words.append(QVariantMap{{QStringLiteral("s"), w.start}, {QStringLiteral("e"), w.end},
                                     {QStringLiteral("i"), w.charStart}, {QStringLiteral("n"), w.charLen}});
        out.append(QVariantMap{{QStringLiteral("start"), e.start}, {QStringLiteral("end"), e.end},
                               {QStringLiteral("sweepEnd"), e.sweepEnd}, {QStringLiteral("text"), e.text},
                               {QStringLiteral("words"), words}, {QStringLiteral("gap"), e.gap},
                               {QStringLiteral("estimated"), e.estimated}});
    }
    return out;
}

int Lyrics::lineAt(const QList<Line> &lines, qint64 ms)
{
    const auto it = std::upper_bound(lines.cbegin(), lines.cend(), ms, [](qint64 v, const Line &l) { return v < l.ms; });
    return int(it - lines.cbegin()) - 1;
}

QString Lyrics::pickFromApi(const QByteArray &json, qint64 lengthMs, QString *kind)
{
    const QJsonDocument doc = QJsonDocument::fromJson(json);
    QJsonArray candidates = doc.isArray() ? doc.array() : QJsonArray{doc.object()};
    // A lyric for another version of the song (a live take, a remix) would drift: the length must
    // be close when both are known.
    auto fits = [lengthMs](const QJsonObject &o) {
        const double d = o.value(QStringLiteral("duration")).toDouble();
        return lengthMs <= 0 || d <= 0 || std::abs(d - lengthMs / 1000.0) <= 4;
    };
    const char *order[] = {"syncedLyrics", "plainLyrics"};
    for (const char *field : order) {
        for (const auto &v : std::as_const(candidates)) {
            const QJsonObject o = v.toObject();
            const QString text = o.value(QLatin1String(field)).toString();
            if (!text.trimmed().isEmpty() && fits(o)) {
                if (kind)
                    *kind = field == order[0] ? QStringLiteral("synced") : QStringLiteral("plain");
                return text;
            }
        }
    }
    for (const auto &v : std::as_const(candidates)) {
        if (v.toObject().value(QStringLiteral("instrumental")).toBool() && fits(v.toObject())) {
            if (kind)
                *kind = QStringLiteral("instrumental");
            return {};
        }
    }
    if (kind)
        kind->clear();
    return {};
}
