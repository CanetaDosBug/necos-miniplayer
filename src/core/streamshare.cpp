#include "streamshare.h"
#include "mediacontroller.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QJSEngine>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QThread>
#include <QUrl>

StreamShare *StreamShare::s_instance = nullptr;

namespace {
bool writeFile(const QString &path, const QByteArray &data)
{
    QSaveFile f(path);
    return f.open(QIODevice::WriteOnly) && f.write(data) == data.size() && f.commit();
}
} // namespace

StreamShare *StreamShare::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new StreamShare(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

StreamShare::StreamShare(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_enabled = s.value(QStringLiteral("stream/enabled"), false).toBool();
    m_folder = s.value(QStringLiteral("stream/folder")).toString();
    if (m_folder.isEmpty())
        m_folder = defaultFolder();

    // A song change arrives in pieces (title, artist, art…): write once they have arrived.
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(400);
    connect(&m_debounce, &QTimer::timeout, this, &StreamShare::update);
    if (auto *media = MediaController::instance()) {
        auto later = [this] {
            if (m_enabled)
                m_debounce.start();
        };
        connect(media, &MediaController::metadataChanged, this, later);
        connect(media, &MediaController::statusChanged, this, later);
        connect(media, &MediaController::activePlayerChanged, this, later);
    }
    // Once the app is gone, a stream overlay shows nothing instead of the last song forever.
    if (auto *app = QCoreApplication::instance())
        connect(app, &QCoreApplication::aboutToQuit, this, [this] {
            if (m_enabled)
                clear(m_folder);
        });
}

StreamShare::~StreamShare()
{
    if (m_enabled)
        clear(m_folder);
    if (s_instance == this)
        s_instance = nullptr;
}

// Nothing playing: an empty text and "playing": false. Only files that are there are rewritten
// (a folder that never had them is left alone).
void StreamShare::clear(const QString &folder)
{
    m_debounce.stop();
    m_lastText.clear();
    if (m_passive)
        return;
    if (!QFile::exists(folder + QStringLiteral("/now-playing.json")) && !QFile::exists(folder + QStringLiteral("/now-playing.txt")))
        return;
    // (Windows won't replace a file while OBS is reading it, which takes a moment; there is no later)
    for (int i = 0; i < 5 && !write(folder, Song{}); ++i)
        QThread::msleep(40);
}

QString StreamShare::defaultFolder()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/necos-miniplayer/now-playing");
}

void StreamShare::setEnabled(bool on)
{
    if (on == m_enabled)
        return;
    m_enabled = on;
    QSettings().setValue(QStringLiteral("stream/enabled"), on);
    emit enabledChanged();
    m_lastText.clear();
    if (on)
        update();
    else
        clear(m_folder);
}

void StreamShare::setFolder(const QString &path)
{
    QString p = path.startsWith(QLatin1String("file:")) ? QUrl(path).toLocalFile() : path;
    if (p.isEmpty())
        p = defaultFolder();
    p = QDir::cleanPath(p);
    if (p == m_folder)
        return;
    if (m_enabled)
        clear(m_folder); // the old folder doesn't keep a song that goes on changing elsewhere
    m_folder = p;
    QSettings().setValue(QStringLiteral("stream/folder"), p == defaultFolder() ? QString() : p);
    emit folderChanged();
    m_lastText.clear();
    if (m_enabled)
        update();
}

void StreamShare::openFolder() const
{
    QDir().mkpath(m_folder);
    QDesktopServices::openUrl(QUrl::fromLocalFile(m_folder));
}

void StreamShare::activate()
{
    m_passive = false;
    if (m_enabled)
        m_debounce.start();
}

void StreamShare::update()
{
    if (!m_enabled || m_passive)
        return;
    Song song;
    if (auto *media = MediaController::instance(); media && media->available()) {
        song.title = media->title();
        song.artist = media->artist();
        song.album = media->album();
        song.artUrl = media->artUrl();
        song.player = media->playerName();
        song.positionMs = media->position();
        song.lengthMs = media->length();
        song.playing = media->playing();
    }
    // The text only changes with the song: pausing rewrites just the .json.
    const QString text = textFor(song);
    // On the first write even silence must replace a song left by an interrupted run.
    const bool withText = m_lastText.isNull() || text != m_lastText || !QFile::exists(m_folder + QStringLiteral("/now-playing.txt"));
    if (write(m_folder, song, withText)) {
        m_lastText = text.isNull() ? QStringLiteral("") : text;
        m_retries = 0;
    } else if (++m_retries <= 5) {
        m_debounce.start(); // Windows won't replace a file while OBS is reading it: again in a moment
    } else {
        m_retries = 0; // no such folder, or not ours: the next song tries again
    }
}

QString StreamShare::textFor(const Song &song)
{
    const QString title = song.title.simplified(), artist = song.artist.simplified();
    if (title.isEmpty())
        return {}; // nothing playing: an empty text source shows nothing
    return artist.isEmpty() ? title : artist + QStringLiteral(" — ") + title;
}

QByteArray StreamShare::jsonFor(const Song &song)
{
    const QJsonObject o{
        {QStringLiteral("title"), song.title},
        {QStringLiteral("artist"), song.artist},
        {QStringLiteral("album"), song.album},
        {QStringLiteral("artUrl"), song.artUrl},
        {QStringLiteral("player"), song.player},
        {QStringLiteral("position"), double(song.positionMs) / 1000.0},
        {QStringLiteral("length"), double(song.lengthMs) / 1000.0},
        {QStringLiteral("playing"), song.playing},
        {QStringLiteral("text"), textFor(song)},
        // `position` was true at this moment (it moves on by itself while `playing`).
        {QStringLiteral("updated"), QDateTime::currentDateTimeUtc().toString(Qt::ISODateWithMs)},
    };
    return QJsonDocument(o).toJson(QJsonDocument::Indented);
}

bool StreamShare::write(const QString &folder, const Song &song, bool withText)
{
    if (!QDir().mkpath(folder))
        return false;
    bool ok = writeFile(folder + QStringLiteral("/now-playing.json"), jsonFor(song));
    if (withText) // UTF-8, one line, no newline at the end: OBS shows exactly this
        ok = writeFile(folder + QStringLiteral("/now-playing.txt"), textFor(song).toUtf8()) && ok;
    return ok;
}
