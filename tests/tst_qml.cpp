// QML tests: shape/path engine, every built-in template rendering, the editor and its shortcuts.
#include "appinfo.h"
#include "audioanalyzer.h"
#include "autoswitch.h"
#include "localization.h"
#include "lyrics.h"
#include "mediacontroller.h"
#include "overlaycontroller.h"
#include "skinmanager.h"
#include "streamshare.h"
#include "updatechecker.h"

#include <QDir>
#include <QQmlEngine>
#include <QStandardPaths>
#include <QtQml/QQmlExtensionPlugin>
#include <QtQuickTest>

Q_IMPORT_QML_PLUGIN(NecosPlugin)

class Setup : public QObject
{
    Q_OBJECT
public slots:
    void applicationAvailable()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test-qml"));
        QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/necos-miniplayer").removeRecursively();
        // The singletons exist before the QML engine, like in the app.
        // The tests read English text, whatever language the machine speaks.
        (new Localization(this))->setLanguage(QStringLiteral("en"));
        new MediaController(this);
        new AudioAnalyzer(this);
        new SkinManager(this);
        new OverlayController(this);
        new AppInfo(this);
        new Lyrics(this);
        new StreamShare(this);
        new AutoSwitch(this);
        new UpdateChecker(this);
    }
    void qmlEngineAvailable(QQmlEngine *engine) { engine->addImportPath(QStringLiteral("qrc:/qt/qml")); }
};

QUICK_TEST_MAIN_WITH_SETUP(necos, Setup)
#include "tst_qml.moc"
