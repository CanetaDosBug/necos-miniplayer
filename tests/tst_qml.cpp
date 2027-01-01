// QML tests: shape/path engine, every built-in template rendering, the editor and its shortcuts.
#include "appinfo.h"
#include "audioanalyzer.h"
#include "autoswitch.h"
#include "localization.h"
#include "lyrics.h"
#include "mediabackend.h"
#include "mediacontroller.h"
#include "overlaycontroller.h"
#include "skinmanager.h"
#include "streamshare.h"
#include "updatechecker.h"

#include <QDir>
#include <QFile>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickStyle>
#include <QSaveFile>
#include <QStandardPaths>
#include <QtQml/QQmlExtensionPlugin>
#include <QtQuickTest>

Q_IMPORT_QML_PLUGIN(NecosPlugin)

// What QML can't do by itself: write (or break) a player file behind the app's back, and read
// the app's own QML sources.
class TestFiles : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;
    Q_INVOKABLE bool write(const QString &path, const QString &text)
    {
        QSaveFile f(path);
        return f.open(QIODevice::WriteOnly) && f.write(text.toUtf8()) >= 0 && f.commit();
    }
    Q_INVOKABLE bool remove(const QString &path) { return QFile::remove(path); }
    Q_INVOKABLE QString read(const QString &path) const
    {
        QFile f(path);
        return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
    }
    // A built-in player of 1.4, as people may still have it: copied, customised, shared.
    Q_INVOKABLE QString oldPlayer(const QString &name) const
    {
        return read(QStringLiteral(QUICK_TEST_SOURCE_DIR "/../data/players-1.4/%1.neco").arg(name));
    }
};

// A music app the tests start and stop.
class TestMusic : public MediaBackend
{
    Q_OBJECT
public:
    explicit TestMusic(MediaController *media) : MediaBackend(media) { media->addBackend(this); }
    Q_INVOKABLE void play(const QString &title)
    {
        TrackInfo song;
        song.title = title;
        song.album = QStringLiteral("Album");
        emit playerAdded(QStringLiteral("test-music"), QStringLiteral("Test music"));
        emit trackChanged(QStringLiteral("test-music"), song);
        emit statusChanged(QStringLiteral("test-music"), QStringLiteral("Playing"));
    }
    Q_INVOKABLE void close() { emit playerRemoved(QStringLiteral("test-music")); }
    void playPause(const QString &) override {}
    void next(const QString &) override {}
    void previous(const QString &) override {}
    void seek(const QString &, qint64, qint64, const QString &) override {}
    void setShuffle(const QString &, bool) override {}
    void setLoop(const QString &, const QString &) override {}
    void setVolume(const QString &, double) override {}
    void raise(const QString &) override {}
    void refreshPosition(const QString &) override {}
};

class Setup : public QObject
{
    Q_OBJECT
public slots:
    void applicationAvailable()
    {
        QQuickStyle::setStyle(QStringLiteral("Fusion")); // the app's
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test-qml"));
        QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/necos-miniplayer").removeRecursively();
        // The singletons exist before the QML engine, like in the app.
        // The tests read English text, whatever language the machine speaks.
        (new Localization(this))->setLanguage(QStringLiteral("en"));
        m_music = new TestMusic(new MediaController(this));
        new AudioAnalyzer(this);
        new SkinManager(this);
        new OverlayController(this);
        new AppInfo(this);
        new Lyrics(this);
        new StreamShare(this);
        new AutoSwitch(this);
        new UpdateChecker(this);
    }
    // While Qt is still there, last to first, like in the app. (Left to ~Setup they outlive the
    // application, and Windows' media controls can't be let go of by then.)
    void cleanupTestCase()
    {
        while (!children().isEmpty())
            delete children().constLast();
    }
    void qmlEngineAvailable(QQmlEngine *engine)
    {
        engine->addImportPath(QStringLiteral("qrc:/qt/qml"));
        engine->rootContext()->setContextProperty(QStringLiteral("TestFiles"), new TestFiles(engine));
        engine->rootContext()->setContextProperty(QStringLiteral("TestMusic"), m_music);
    }

private:
    TestMusic *m_music = nullptr;
};

QUICK_TEST_MAIN_WITH_SETUP(necos, Setup)
#include "tst_qml.moc"
