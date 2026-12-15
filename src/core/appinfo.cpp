#include "appinfo.h"
#include "buildconfig.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QFile>
#include <QJSEngine>
#include <QSettings>
#include <QUrl>

AppInfo *AppInfo::s_instance = nullptr;

namespace {
QString readResource(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}
constexpr int kNudgeAfter = 3; // own players
} // namespace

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

QString AppInfo::licenseText() const { return readResource(QStringLiteral(":/docs/LICENSE")); }
QString AppInfo::thirdPartyText() const { return readResource(QStringLiteral(":/docs/THIRD-PARTY.md")); }

void AppInfo::openSupport() const
{
    if (!supportUrl().isEmpty())
        QDesktopServices::openUrl(QUrl(supportUrl()));
}
