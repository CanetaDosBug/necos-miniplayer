#include "appinfo.h"
#include "buildconfig.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QFile>
#include <QFont>
#include <QGuiApplication>
#include <QJSEngine>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

#ifdef Q_OS_WIN
#include <windows.h>
#endif
#ifdef __GLIBC__
#include <malloc.h>
#endif

AppInfo *AppInfo::s_instance = nullptr;

namespace {
QString readResource(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}
constexpr int kNudgeAfter = 3; // own players
} // namespace

QString AppInfo::appImage()
{
    const QString path = qEnvironmentVariable("APPIMAGE");
    // Programs started from another AppImage (a terminal, a launcher) inherit its variables:
    // ours only when this program is inside the mount.
    const QString mount = qEnvironmentVariable("APPDIR");
    if (!mount.isEmpty() && !QCoreApplication::applicationFilePath().startsWith(mount + QLatin1Char('/')))
        return {};
    return path;
}

QSize AppInfo::roomForWindow() const
{
    const QScreen *screen = QGuiApplication::primaryScreen();
    if (!screen || QGuiApplication::platformName() == QLatin1String("offscreen")) // (pictures and tests)
        return {10000, 10000};
    return screen->availableSize() - QSize(16, 40);
}

void AppInfo::smoothInGray(QObject *text) const
{
    QFont font = text->property("font").value<QFont>();
    font.setStyleStrategy(QFont::StyleStrategy(font.styleStrategy() | QFont::NoSubpixelAntialias));
    text->setProperty("font", font); // (its font.family, font.pixelSize… stay bound)
}

QString AppInfo::programPath()
{
    const QString image = appImage();
    return image.isEmpty() ? QCoreApplication::applicationFilePath() : image;
}

AppInfo *AppInfo::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new AppInfo(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

AppInfo::AppInfo(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_welcomeStrip = s.value(QStringLiteral("app/welcomeStrip"), false).toBool();
    m_supportNudge = !supportUrl().isEmpty() && s.value(QStringLiteral("support/nudge"), false).toBool();
    const QVariant motion = s.value(QStringLiteral("app/reduceMotion"));
    m_reduceMotion = motion.isValid() ? motion.toBool() : systemReducesMotion();
}

AppInfo::~AppInfo()
{
    if (s_instance == this)
        s_instance = nullptr;
}

QString AppInfo::version() const { return QCoreApplication::applicationVersion().isEmpty() ? QStringLiteral(PROJECT_VERSION) : QCoreApplication::applicationVersion(); }
QString AppInfo::supportUrl() { return QStringLiteral(NECO_SUPPORT_URL).trimmed(); }
QString AppInfo::websiteUrl() { return QStringLiteral(NECO_WEBSITE_URL).trimmed(); }
QString AppInfo::issuesUrl() { return QStringLiteral(NECO_ISSUES_URL).trimmed(); }

QByteArray AppInfo::userAgent()
{
    QByteArray ua = "necos-miniplayer/" PROJECT_VERSION;
    const QString site = websiteUrl();
    ua += site.isEmpty() ? QByteArray(" (Neco's Miniplayer, open source)") : " (+" + site.toUtf8() + ')';
    return ua;
}

void AppInfo::showWelcomeStrip()
{
    if (m_welcomeStrip)
        return;
    m_welcomeStrip = true;
    QSettings().setValue(QStringLiteral("app/welcomeStrip"), true);
    emit welcomeStripChanged();
}

void AppInfo::dismissWelcomeStrip()
{
    if (!m_welcomeStrip)
        return;
    m_welcomeStrip = false;
    QSettings().setValue(QStringLiteral("app/welcomeStrip"), false);
    emit welcomeStripChanged();
}

void AppInfo::releaseMemory()
{
#ifdef __GLIBC__
    // The C library keeps what was freed for the next time, which may be days away. Once more when
    // Qt has dropped the pictures that nothing shows: it holds them for half a minute.
    for (const int ms : {1000, 40000})
        QTimer::singleShot(ms, this, [] { malloc_trim(0); });
#endif
}

void AppInfo::notePlayerCreated()
{
    QSettings s;
    const int made = s.value(QStringLiteral("support/playersMade"), 0).toInt() + 1;
    s.setValue(QStringLiteral("support/playersMade"), made);
    // Once ever: "nudged" stays true even after the note is closed.
    if (made < kNudgeAfter || supportUrl().isEmpty() || s.value(QStringLiteral("support/nudged"), false).toBool())
        return;
    s.setValue(QStringLiteral("support/nudged"), true);
    s.setValue(QStringLiteral("support/nudge"), true);
    m_supportNudge = true;
    emit supportNudgeChanged();
}

void AppInfo::dismissSupportNudge()
{
    QSettings().setValue(QStringLiteral("support/nudge"), false);
    if (!m_supportNudge)
        return;
    m_supportNudge = false;
    emit supportNudgeChanged();
}

void AppInfo::setReduceMotion(bool on)
{
    QSettings().setValue(QStringLiteral("app/reduceMotion"), on);
    if (on == m_reduceMotion)
        return;
    m_reduceMotion = on;
    emit reduceMotionChanged();
}

bool AppInfo::systemReducesMotion()
{
#ifdef Q_OS_WIN
    BOOL animate = TRUE;
    if (SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &animate, 0))
        return !animate;
    return false;
#else
    const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    // KDE Plasma: "Animation speed" all the way to "Instant".
    const QSettings kde(config + QStringLiteral("/kdeglobals"), QSettings::IniFormat);
    if (kde.value(QStringLiteral("KDE/AnimationDurationFactor"), 1.0).toDouble() <= 0.0)
        return true;
    // GNOME and other GTK desktops write their "Animations" switch here.
    for (const char *ini : {"/gtk-4.0/settings.ini", "/gtk-3.0/settings.ini"}) {
        const QSettings gtk(config + QLatin1String(ini), QSettings::IniFormat);
        const QString v = gtk.value(QStringLiteral("Settings/gtk-enable-animations")).toString().toLower();
        if (v == QLatin1String("false") || v == QLatin1String("0"))
            return true;
    }
    return false;
#endif
}

QString AppInfo::licenseText() const { return readResource(QStringLiteral(":/docs/LICENSE")); }
QString AppInfo::thirdPartyText() const { return readResource(QStringLiteral(":/docs/THIRD-PARTY.md")); }

void AppInfo::openSupport() const
{
    if (!supportUrl().isEmpty())
        QDesktopServices::openUrl(QUrl(supportUrl()));
}
