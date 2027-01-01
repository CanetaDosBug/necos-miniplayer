#include "likedsongs.h"

#include <QBuffer>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>

LikedSongs::LikedSongs(QObject *parent)
    : QObject(parent)
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/necos-miniplayer");
    m_path = dir + QStringLiteral("/liked-songs.json");
    m_artDir = dir + QStringLiteral("/liked-art");
    QFile f(m_path);
    if (!f.exists())
        return;
    if (!f.open(QIODevice::ReadOnly)) {
        m_readOnly = true; // there, but unreadable: leave it alone rather than replace it
        return;
    }
    const QByteArray data = f.readAll();
    if (f.error() != QFileDevice::NoError) {
        m_readOnly = true; // a short read doesn't mean a damaged list
        return;
    }
    f.close();
    if (data.trimmed().isEmpty())
        return;
    QJsonParseError error;
    const QJsonDocument doc = QJsonDocument::fromJson(data, &error);
    if (error.error == QJsonParseError::NoError && doc.isArray()) {
        m_items = doc.array();
        return;
    }
    // A damaged list is put aside, never written over with an empty one: the songs in it can
    // still be rescued by hand. (A second damaged file gets its own name.)
    QString backup = m_path + QStringLiteral(".bad");
    for (int i = 2; QFile::exists(backup); ++i)
        backup = m_path + QStringLiteral(".bad-%1").arg(i);
    if (QFile::rename(m_path, backup))
        qWarning("liked-songs.json could not be read (%s): moved to %s", qPrintable(error.errorString()), qPrintable(backup));
    else
        m_readOnly = true; // couldn't move it either: keep it as it is
}

QString LikedSongs::keyOf(const QString &title, const QString &artist)
{
    return title.trimmed().toCaseFolded() + QLatin1Char('\x1f') + artist.trimmed().toCaseFolded();
}

QVariantList LikedSongs::list() const
{
    QVariantList out;
    for (int i = m_items.size() - 1; i >= 0; --i) {
        QVariantMap m = m_items.at(i).toObject().toVariantMap();
        m.insert(QStringLiteral("index"), i);
        out << m;
    }
    return out;
}

bool LikedSongs::contains(const QString &title, const QString &artist) const
{
    if (title.isEmpty())
        return false;
    const QString key = keyOf(title, artist);
    for (const auto &v : m_items) {
        const QJsonObject o = v.toObject();
        if (keyOf(o.value(QStringLiteral("title")).toString(), o.value(QStringLiteral("artist")).toString()) == key)
            return true;
    }
    return false;
}

// Browsers hand out album art as temporary files: keep a copy, or it vanishes with the tab.
QString LikedSongs::keepArt(const QString &artUrl) const
{
    const QUrl url(artUrl);
    if (m_readOnly || !url.isLocalFile())
        return artUrl; // https art (Spotify, YouTube…) stays reachable
    QFile f(url.toLocalFile());
    if (!f.open(QIODevice::ReadOnly) || f.size() > 8 * 1024 * 1024)
        return {};
    QByteArray data = f.readAll();
    // Only pictures are copied (the "art" a player names could be any file of yours).
    QBuffer buffer(&data);
    if (QImageReader(&buffer).format().isEmpty())
        return {};
    QDir().mkpath(m_artDir);
    const QString path = m_artDir + QLatin1Char('/') + QString::fromLatin1(QCryptographicHash::hash(data, QCryptographicHash::Sha1).toHex())
                         + QStringLiteral(".img");
    if (QFileInfo(path).size() != data.size()) {
        QSaveFile out(path);
        if (!out.open(QIODevice::WriteOnly) || out.write(data) != data.size() || !out.commit())
            return {};
    }
    return QUrl::fromLocalFile(path).toString();
}

// The copy of an album's art goes away with the last liked song that shows it.
void LikedSongs::dropArtIfUnused(const QString &artUrl) const
{
    const QUrl url(artUrl);
    const QFileInfo file(url.toLocalFile());
    static const QRegularExpression ours(QStringLiteral("^[a-f0-9]{40}\\.img$"));
    if (!url.isLocalFile() || file.absolutePath() != QFileInfo(m_artDir).absoluteFilePath() || !ours.match(file.fileName()).hasMatch())
        return; // not one of our copies
    for (const auto &v : m_items) {
        if (v.toObject().value(QStringLiteral("art")).toString() == artUrl)
            return;
    }
    QFile::remove(url.toLocalFile());
}

bool LikedSongs::toggle(const TrackInfo &t, const QString &appName)
{
    if (t.title.trimmed().isEmpty())
        return false;
    const QString key = keyOf(t.title, t.artist);
    for (int i = 0; i < m_items.size(); ++i) {
        const QJsonObject o = m_items.at(i).toObject();
        if (keyOf(o.value(QStringLiteral("title")).toString(), o.value(QStringLiteral("artist")).toString()) == key) {
            remove(i);
            return contains(t.title, t.artist);
        }
    }
    const QString art = keepArt(t.artUrl);
    QJsonArray items = m_items;
    items.append(QJsonObject{
        {QStringLiteral("title"), t.title},
        {QStringLiteral("artist"), t.artist},
        {QStringLiteral("album"), t.album},
        {QStringLiteral("app"), appName},
        {QStringLiteral("art"), art},
        {QStringLiteral("date"), QDateTime::currentDateTime().toString(Qt::ISODate)},
    });
    if (save(items))
        return true;
    if (!m_readOnly)
        dropArtIfUnused(art);
    return false;
}

void LikedSongs::remove(int index)
{
    if (index < 0 || index >= m_items.size())
        return;
    const QString art = m_items.at(index).toObject().value(QStringLiteral("art")).toString();
    QJsonArray items = m_items;
    items.removeAt(index);
    if (save(items))
        dropArtIfUnused(art);
}

bool LikedSongs::save(const QJsonArray &items)
{
    QDir().mkpath(QFileInfo(m_path).path());
    QSaveFile f(m_path);
    const QByteArray data = QJsonDocument(items).toJson(QJsonDocument::Indented);
    if (m_readOnly || !f.open(QIODevice::WriteOnly) || f.write(data) != data.size() || !f.commit()) {
        emit saveFailed(tr("Could not save your liked songs."));
        return false;
    }
    m_items = items;
    emit changed();
    return true;
}

QString LikedSongs::exportCsv(const QUrl &file) const
{
    QString path = file.isLocalFile() ? file.toLocalFile() : file.toString();
    if (!path.endsWith(QLatin1String(".csv"), Qt::CaseInsensitive))
        path += QStringLiteral(".csv");
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly))
        return tr("Could not write to %1").arg(path);
    auto cell = [](QString s) {
        // A title like "=HYPERLINK(…)" must stay text when the file is opened in a spreadsheet.
        static const QString formulaStart = QStringLiteral("=+-@\t\r");
        if (!s.isEmpty() && formulaStart.contains(s.front()))
            s.prepend(QLatin1Char('\''));
        return QLatin1Char('"') + s.replace(QLatin1Char('"'), QStringLiteral("\"\"")) + QLatin1Char('"');
    };
    // Excel takes a file without this mark for an old one, and spoils every accent in it.
    QByteArray out = "\xEF\xBB\xBF" "title,artist,album,app,date\n";
    for (const auto &v : m_items) {
        const QJsonObject o = v.toObject();
        out += (cell(o.value(QStringLiteral("title")).toString()) + QLatin1Char(',') + cell(o.value(QStringLiteral("artist")).toString())
                + QLatin1Char(',') + cell(o.value(QStringLiteral("album")).toString()) + QLatin1Char(',')
                + cell(o.value(QStringLiteral("app")).toString()) + QLatin1Char(',') + cell(o.value(QStringLiteral("date")).toString())
                + QLatin1Char('\n'))
                   .toUtf8();
    }
    f.write(out);
    return f.commit() ? QString() : tr("Could not write to %1").arg(path);
}
