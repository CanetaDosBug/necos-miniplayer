#pragma once

#include "mediabackend.h"

#include <QJsonArray>
#include <QObject>
#include <QUrl>
#include <QVariantList>

// Songs you liked with the ♥ button, from any app (Spotify, a browser, VLC…). Music apps don't
// let other programs "like" for them, so the list lives here, with the album art saved, and you
// can open each song on Spotify, YouTube Music or YouTube later.
class LikedSongs : public QObject
{
    Q_OBJECT
public:
    explicit LikedSongs(QObject *parent);

    QVariantList list() const; // newest first: {title, artist, album, app, art, date}
    bool contains(const QString &title, const QString &artist) const;
    bool toggle(const TrackInfo &track, const QString &appName); // true = liked now
    void remove(int index);
    QString exportCsv(const QUrl &file) const; // "" = ok, else an error

signals:
    void changed();
    void saveFailed(const QString &message);

private:
    bool save(const QJsonArray &items);
    static QString keyOf(const QString &title, const QString &artist);
    QString keepArt(const QString &artUrl) const;
    void dropArtIfUnused(const QString &artUrl) const;

    QJsonArray m_items;
    bool m_readOnly = false; // the file on disk couldn't be read nor put aside: never replace it
    QString m_path;
    QString m_artDir;
};
