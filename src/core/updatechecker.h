#pragma once

#include <QObject>
#include <QPointer>
#include <QString>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QNetworkAccessManager;
class QNetworkReply;
class QQmlEngine;

// "Check for updates": once a day, asks GitHub for the latest release of the repository the app
// was built for (NECO_UPDATE_REPO) and says so when it is newer. Nothing is downloaded or
// installed. Builds without a repository (or with NECO_DISABLE_UPDATE_CHECK, for stores and
// Flatpak) don't have it at all.
class UpdateChecker : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Updates)
    QML_SINGLETON
    Q_PROPERTY(bool supported READ supported CONSTANT)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    // A newer version is out (and wasn't dismissed): its version and its release page.
    Q_PROPERTY(bool available READ available NOTIFY resultChanged)
    Q_PROPERTY(QString latestVersion READ latestVersion NOTIFY resultChanged)
    Q_PROPERTY(QString releaseUrl READ releaseUrl NOTIFY resultChanged)

public:
    // No default argument on purpose (see MediaController).
    explicit UpdateChecker(QObject *parent);
    ~UpdateChecker() override;
    static UpdateChecker *instance() { return s_instance; }
    static UpdateChecker *create(QQmlEngine *, QJSEngine *);

    static bool supported();
    bool enabled() const { return m_enabled; }
    void setEnabled(bool on);
    bool available() const;
    QString latestVersion() const { return m_latest; }
    QString releaseUrl() const { return m_url; }

    // Starts the daily check (the app calls it; tests and `--render` never do).
    void start();
    Q_INVOKABLE void checkNow();
    Q_INVOKABLE void dismiss(); // hides the banner until an even newer version comes out
    Q_INVOKABLE void openRelease() const;

    // Semantic versions: "v1.10.0" > "1.9.2" > "1.9.2-beta.1"; -1, 0 or 1.
    static int compareVersions(const QString &a, const QString &b);
    // GitHub's answer for /releases/latest → {version (tag without "v"), url}; empty if unusable.
    static QPair<QString, QString> parseRelease(const QByteArray &json);
    void setApiBase(const QString &url) { m_api = url; } // tests

signals:
    void enabledChanged();
    void resultChanged();

private:
    void maybeCheck();

    static UpdateChecker *s_instance;
    bool m_enabled = true;
    QString m_latest, m_url, m_dismissed;
    QString m_api = QStringLiteral("https://api.github.com");
    QTimer m_timer;
    QNetworkAccessManager *m_nam = nullptr;
    QPointer<QNetworkReply> m_reply;
};
