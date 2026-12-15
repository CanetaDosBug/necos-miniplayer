#pragma once

#include <QList>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QNetworkAccessManager;
class QNetworkReply;
class QQmlEngine;

// Synced lyrics for the song that is playing, line by line, following its position. They come
// from LRCLIB (lrclib.net, free and open), only when "Fetch lyrics online" is on (off by default)
// and something on screen shows them, and they are kept in the cache folder afterwards.
class Lyrics : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Lyrics)
    QML_SINGLETON
    // The setting: may the app ask lrclib.net for lyrics?
    Q_PROPERTY(bool online READ online WRITE setOnline NOTIFY onlineChanged)
    // Something shows lyrics right now (a player with a lyrics element, the editor): only then
    // are they looked up.
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // "off" (setting off), "idle" (nothing playing), "loading", "synced", "plain" (only lyrics
    // without timing), "instrumental", "notfound" or "error" (no connection…).
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool synced READ synced NOTIFY statusChanged)
    Q_PROPERTY(QStringList lines READ lines NOTIFY linesChanged)
    // The line being sung (-1 = before the first one), its neighbours, and when it starts/ends (ms).
    Q_PROPERTY(int currentIndex READ currentIndex NOTIFY lineChanged)
    Q_PROPERTY(QString previousLine READ previousLine NOTIFY lineChanged)
    Q_PROPERTY(QString currentLine READ currentLine NOTIFY lineChanged)
    Q_PROPERTY(QString nextLine READ nextLine NOTIFY lineChanged)
    Q_PROPERTY(qint64 lineStart READ lineStart NOTIFY lineChanged)
    Q_PROPERTY(qint64 lineEnd READ lineEnd NOTIFY lineChanged)

public:
    struct Line {
        qint64 ms = 0;
        QString text;
    };

    // No default argument on purpose (see MediaController).
    explicit Lyrics(QObject *parent);
    ~Lyrics() override;
    static Lyrics *instance() { return s_instance; }
    static Lyrics *create(QQmlEngine *, QJSEngine *);

    bool online() const { return m_online; }
    void setOnline(bool on);
    bool active() const { return m_active; }
    void setActive(bool on);
    // For --snapshot and --render: the setting can be shown, but nothing is ever looked up.
    void setPassive();
    QString status() const { return m_status; }
    bool synced() const { return m_status == QLatin1String("synced"); }
    QStringList lines() const;
    int currentIndex() const { return m_index; }
    QString previousLine() const { return lineText(m_index - 1); }
    QString currentLine() const { return lineText(m_index); }
    QString nextLine() const { return lineText(m_index + 1); }
    qint64 lineStart() const;
    qint64 lineEnd() const;

    // LRC text → timed lines, sorted (several stamps on one line, [offset:], metadata tags and
    // junk are all handled).
    static QList<Line> parseLrc(const QString &lrc);
    // The line playing at `ms` (-1 before the first one).
    static int lineAt(const QList<Line> &lines, qint64 ms);
    // What LRCLIB answered (/api/get: one object, /api/search: a list): the synced lyrics if any,
    // else the plain ones. `kind` = "synced", "plain", "instrumental" or "" (nothing usable).
    static QString pickFromApi(const QByteArray &json, qint64 lengthMs, QString *kind);
    // Cache file name (without extension) for a song.
    static QString cacheKey(const QString &title, const QString &artist, const QString &album, qint64 lengthMs);
    // Where lyrics are kept (and the base URL asked, for tests).
    QString cacheFolder() const { return m_cacheDir; }
    void setApiBase(const QString &url) { m_api = url; }
    // Loads lyrics for a song right away (the cache, else the network). Normally follows Media.
    void lookUp(const QString &title, const QString &artist, const QString &album, qint64 lengthMs);
    void updatePosition(qint64 ms);

signals:
    void onlineChanged();
    void activeChanged();
    void statusChanged();
    void linesChanged();
    void lineChanged();

private:
    QString lineText(int i) const { return i >= 0 && i < m_lines.size() ? m_lines.at(i).text : QString(); }
    void follow();          // what Media plays now → lookUp (debounced)
    void setStatus(const QString &s);
    void setLyrics(const QString &kind, const QString &text);
    void fetch(bool search);
    void cancel();
    void finished(QNetworkReply *reply, bool search);
    void store(const QString &ext, const QString &text);

    static Lyrics *s_instance;
    bool m_online = false;
    bool m_active = false;
    bool m_passive = false;
    QString m_status = QStringLiteral("off");
    QString m_cacheDir;
    QString m_api = QStringLiteral("https://lrclib.net");
    QList<Line> m_lines;
    int m_index = -1;
    // The song being looked up / shown.
    QString m_title, m_artist, m_album, m_key;
    qint64 m_length = 0;
    QTimer m_debounce;
    QNetworkAccessManager *m_nam = nullptr;
    QPointer<QNetworkReply> m_reply;
};
