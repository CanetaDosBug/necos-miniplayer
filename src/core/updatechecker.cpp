#include "updatechecker.h"
#include "appinfo.h"
#include "buildconfig.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QJSEngine>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSettings>
#include <QUrl>

UpdateChecker *UpdateChecker::s_instance = nullptr;

namespace {
QString repo() { return QStringLiteral(NECO_UPDATE_REPO).trimmed(); }
QString appVersion()
{
    return QCoreApplication::applicationVersion().isEmpty() ? QStringLiteral(PROJECT_VERSION) : QCoreApplication::applicationVersion();
}
} // namespace

UpdateChecker *UpdateChecker::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new UpdateChecker(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

UpdateChecker::UpdateChecker(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_enabled = s.value(QStringLiteral("updates/check"), true).toBool();
    // The last answer, so the banner is there right away (until the next check).
    m_latest = s.value(QStringLiteral("updates/latest")).toString();
    m_url = s.value(QStringLiteral("updates/url")).toString();
    m_dismissed = s.value(QStringLiteral("updates/dismissed")).toString();
    m_timer.setInterval(3 * 60 * 60 * 1000); // looks every few hours whether a day went by
    connect(&m_timer, &QTimer::timeout, this, &UpdateChecker::maybeCheck);
}

UpdateChecker::~UpdateChecker()
{
    if (s_instance == this)
        s_instance = nullptr;
}

bool UpdateChecker::supported() { return !NECO_DISABLE_UPDATE_CHECK && !repo().isEmpty(); }

bool UpdateChecker::available() const
{
    return supported() && m_enabled && !m_latest.isEmpty() && compareVersions(m_latest, appVersion()) > 0
           && compareVersions(m_latest, m_dismissed) != 0;
}

void UpdateChecker::setEnabled(bool on)
{
    if (on == m_enabled)
        return;
    m_enabled = on;
    QSettings().setValue(QStringLiteral("updates/check"), on);
    emit enabledChanged();
    emit resultChanged();
    if (on)
        maybeCheck();
}

void UpdateChecker::start()
{
    if (!supported())
        return;
    m_timer.start();
    QTimer::singleShot(20 * 1000, this, &UpdateChecker::maybeCheck); // not while the app starts up
}

void UpdateChecker::maybeCheck()
{
    if (!supported() || !m_enabled)
        return;
    const QDateTime last = QSettings().value(QStringLiteral("updates/lastCheck")).toDateTime();
    const auto now = QDateTime::currentDateTimeUtc();
    if (last.isValid() && last <= now && last.secsTo(now) < 24 * 60 * 60)
        return;
    checkNow();
}

void UpdateChecker::checkNow()
{
    if (!supported() || m_reply)
        return;
    if (!m_nam)
        m_nam = new QNetworkAccessManager(this);
    QNetworkRequest req(QUrl(m_api + QStringLiteral("/repos/%1/releases/latest").arg(repo())));
    req.setHeader(QNetworkRequest::UserAgentHeader, AppInfo::userAgent());
    req.setRawHeader("Accept", "application/vnd.github+json");
    req.setTransferTimeout(15000);
    m_reply = m_nam->get(req);
    constexpr qint64 limit = 1024 * 1024;
    m_reply->setReadBufferSize(limit + 1);
    connect(m_reply, &QNetworkReply::readyRead, this, [reply = m_reply.data()] {
        if (reply->bytesAvailable() > limit)
            reply->abort(); // otherwise a full buffer waits for a read that waits for finished()
    });
    connect(m_reply, &QNetworkReply::finished, this, [this, reply = m_reply.data()] {
        reply->deleteLater();
        m_reply = nullptr;
        if (reply->error() != QNetworkReply::NoError)
            return; // offline: try again later
        const auto [version, url] = parseRelease(reply->read(limit));
        if (version.isEmpty())
            return;
        QSettings s;
        s.setValue(QStringLiteral("updates/lastCheck"), QDateTime::currentDateTimeUtc());
        m_latest = version;
        m_url = url;
        s.setValue(QStringLiteral("updates/latest"), m_latest);
        s.setValue(QStringLiteral("updates/url"), m_url);
        emit resultChanged();
    });
}

void UpdateChecker::dismiss()
{
    m_dismissed = m_latest;
    QSettings().setValue(QStringLiteral("updates/dismissed"), m_dismissed);
    emit resultChanged();
}

void UpdateChecker::openRelease() const
{
    const QUrl url(m_url);
    // Only ever a GitHub page: whatever the answer said, nothing else gets opened.
    if (url.scheme() == QLatin1String("https") && url.host() == QLatin1String("github.com"))
        QDesktopServices::openUrl(url);
}

int UpdateChecker::compareVersions(const QString &a, const QString &b)
{
    static const QRegularExpression rx(QStringLiteral("^\\s*[vV]?(\\d+(?:\\.\\d+)*)(?:-([0-9A-Za-z.-]+))?"));
    const auto ma = rx.match(a), mb = rx.match(b);
    if (!ma.hasMatch() || !mb.hasMatch())
        return ma.hasMatch() ? 1 : mb.hasMatch() ? -1 : 0; // a real version beats garbage
    const QStringList na = ma.captured(1).split(QLatin1Char('.')), nb = mb.captured(1).split(QLatin1Char('.'));
    for (int i = 0; i < std::max(na.size(), nb.size()); ++i) {
        const qlonglong x = na.value(i, QStringLiteral("0")).toLongLong(), y = nb.value(i, QStringLiteral("0")).toLongLong();
        if (x != y)
            return x < y ? -1 : 1;
    }
    // 1.3.0-beta comes before 1.3.0; two pre-releases compare part by part.
    const QString pa = ma.captured(2), pb = mb.captured(2);
    if (pa.isEmpty() || pb.isEmpty())
        return pa.isEmpty() == pb.isEmpty() ? 0 : pa.isEmpty() ? 1 : -1;
    const QStringList ia = pa.split(QLatin1Char('.')), ib = pb.split(QLatin1Char('.'));
    for (int i = 0; i < std::max(ia.size(), ib.size()); ++i) {
        if (i >= ia.size() || i >= ib.size())
            return i >= ia.size() ? -1 : 1;
        bool da = false, db = false;
        const qlonglong x = ia[i].toLongLong(&da), y = ib[i].toLongLong(&db);
        if (da && db && x != y)
            return x < y ? -1 : 1;
        if (da != db)
            return da ? -1 : 1; // numbers come before words
        if (const int c = ia[i].compare(ib[i]); !da && c != 0)
            return c < 0 ? -1 : 1;
    }
    return 0;
}

QPair<QString, QString> UpdateChecker::parseRelease(const QByteArray &json)
{
    const QJsonObject o = QJsonDocument::fromJson(json).object();
    if (o.value(QStringLiteral("draft")).toBool() || o.value(QStringLiteral("prerelease")).toBool())
        return {};
    QString tag = o.value(QStringLiteral("tag_name")).toString().trimmed();
    if (tag.startsWith(QLatin1Char('v')) || tag.startsWith(QLatin1Char('V')))
        tag.remove(0, 1);
    static const QRegularExpression ok(QStringLiteral("^\\d+(\\.\\d+){0,3}(-[0-9A-Za-z.-]+)?$"));
    if (!ok.match(tag).hasMatch())
        return {};
    return {tag, o.value(QStringLiteral("html_url")).toString()};
}
