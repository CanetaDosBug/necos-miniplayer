#pragma once

#include "mediabackend.h"

#include <QCryptographicHash>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QUrl>
#include <memory>
#include <mutex>

namespace Smtc {
// The way from Windows' threads back to the object that lives on the GUI's. An answer may come
// while the object is going away: after close() nothing is delivered any more.
template<typename T>
class Gui {
    struct State {
        std::mutex mutex;
        T *owner;
    };
    std::shared_ptr<State> state = std::make_shared<State>();

public:
    explicit Gui(T *owner) { state->owner = owner; }

    void close()
    {
        std::lock_guard lock(state->mutex);
        state->owner = nullptr;
    }

    template<typename F>
    void post(F fn) const
    {
        std::lock_guard lock(state->mutex);
        if (state->owner) {
            QMetaObject::invokeMethod(state->owner, [s = state, fn] {
                if (s->owner)
                    fn(s->owner);
            }, Qt::QueuedConnection);
        }
    }
};

// One song per session. Both the properties and the picture can arrive after the next song.
struct Song {
    quint64 request = 0;
    TrackInfo track;

    bool update(quint64 asked, TrackInfo next)
    {
        if (asked != request)
            return false;
        next.lengthMs = track.lengthMs; // comes separately, from the timeline
        if (next.title == track.title && next.artist == track.artist && next.album == track.album)
            next.artUrl = track.artUrl;
        track = next;
        return true;
    }

    bool updateArt(quint64 asked, const QString &dir, const QByteArray &data)
    {
        if (asked != request || data.isEmpty())
            return false;
        const QString name = QString::fromLatin1(QCryptographicHash::hash(data, QCryptographicHash::Sha1).toHex());
        const QString path = dir + QLatin1Char('/') + name + QStringLiteral(".img");
        if (QFileInfo(path).size() != data.size()) { // older versions could leave a short file
            QSaveFile f(path);
            if (!f.open(QIODevice::WriteOnly) || f.write(data) != data.size() || !f.commit())
                return false;
        }
        const QString url = QUrl::fromLocalFile(path).toString();
        if (track.artUrl == url)
            return false;
        track.artUrl = url;
        return true;
    }
};

inline qint64 timelineAge(qint64 ago)
{
    return ago > 0 && ago < 6 * 3600 * 1000 ? ago : 0;
}

// Windows gives the song's time with the hour it was taken. The same one read again has aged by
// what really went by, even if the computer's clock was set in between.
struct Timeline {
    QElapsedTimer elapsed;
    qint64 stamp = 0, position = 0, initialAge = 0;

    qint64 age(qint64 updated, qint64 pos, qint64 now)
    {
        if (elapsed.isValid() && stamp == updated && position == pos)
            return initialAge + elapsed.elapsed();
        stamp = updated;
        position = pos;
        initialAge = timelineAge(now - updated);
        if (initialAge || now == updated)
            elapsed.start();
        else
            elapsed.invalidate();
        return initialAge;
    }
};

inline void trimArt(const QString &dir, const QSet<QString> &inUse, qint64 budget = 128 * 1024 * 1024)
{
    static const QRegularExpression ours(QStringLiteral("^[a-f0-9]{40}\\.img$"));
    for (const auto &file : QDir(dir).entryInfoList({QStringLiteral("*.img")}, QDir::Files, QDir::Time)) {
        if (!ours.match(file.fileName()).hasMatch())
            continue;
        budget -= file.size();
        if (budget < 0 && !inUse.contains(QUrl::fromLocalFile(file.filePath()).toString()))
            QFile::remove(file.filePath());
    }
}
} // namespace Smtc
