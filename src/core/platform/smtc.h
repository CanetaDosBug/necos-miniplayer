#pragma once

#include "mediabackend.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QSet>
#include <QUrl>

namespace Smtc {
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

inline void trimArt(const QString &dir, const QSet<QString> &inUse, qint64 budget = 128 * 1024 * 1024)
{
    for (const auto &file : QDir(dir).entryInfoList({QStringLiteral("*.img")}, QDir::Files, QDir::Time)) {
        budget -= file.size();
        if (budget < 0 && !inUse.contains(QUrl::fromLocalFile(file.filePath()).toString()))
            QFile::remove(file.filePath());
    }
}
} // namespace Smtc
