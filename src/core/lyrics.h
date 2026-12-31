#pragma once

#include <QList>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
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
    // This song has lyrics: at least one line with words in it, timed or not. While the next
    // song's are looked up it stays as it was, so what shows up with them doesn't blink.
    Q_PROPERTY(bool found READ found NOTIFY foundChanged)
    Q_PROPERTY(QStringList lines READ lines NOTIFY linesChanged)
    // The line being sung (-1 = before the first one), its neighbours, and when it starts/ends (ms).
    Q_PROPERTY(int currentIndex READ currentIndex NOTIFY lineChanged)
    Q_PROPERTY(QString previousLine READ previousLine NOTIFY lineChanged)
    Q_PROPERTY(QString currentLine READ currentLine NOTIFY lineChanged)
    Q_PROPERTY(QString nextLine READ nextLine NOTIFY lineChanged)
    Q_PROPERTY(qint64 lineStart READ lineStart NOTIFY lineChanged)
    Q_PROPERTY(qint64 lineEnd READ lineEnd NOTIFY lineChanged)
    // Every line of the song with its timing, for players that scroll through them:
    // [{start, end, sweepEnd, text, words: [{s, e, i, n}], gap, estimated}] (ms, word i/n = the
    // characters it covers). `gap` items are the long breaks between lines (start = end of the
    // singing, end = the next line); plain lyrics have start = -1. See buildTimeline().
    Q_PROPERTY(QVariantList timeline READ timeline NOTIFY linesChanged)
    // Lyrics timing (ms, positive = the lyrics come later): the setting for every song, the
    // correction of this song (remembered per song), and both together.
    Q_PROPERTY(int globalOffset READ globalOffset WRITE setGlobalOffset NOTIFY offsetChanged)
    Q_PROPERTY(int songOffset READ songOffset NOTIFY offsetChanged)
    Q_PROPERTY(int offset READ offset NOTIFY offsetChanged)
    // A song is known (its lyrics can be timed or searched again).
    Q_PROPERTY(bool hasSong READ hasSong NOTIFY linesChanged)

public:
    // A timed piece of a line (enhanced LRC "<mm:ss.xx>"): when it starts and which characters of
    // the line's text it covers. `end` is only known from a stamp that closes the line (else -1).
    struct Word {
        qint64 start = 0;
        int charStart = 0;
        int charLen = 0;
        qint64 end = -1;
    };
    struct Line {
        qint64 ms = 0;
        QString text;
        QList<Word> words;
        qint64 endMs = -1; // a closing word stamp ("… word <00:12.00>"): the singing ends there
    };
    // One item of the timeline (see the property).
    struct Entry {
        qint64 start = 0;
        qint64 end = 0;
        qint64 sweepEnd = 0;
        QString text;
        QList<Word> words; // with their ends filled in
        bool gap = false;
        bool estimated = true; // no word timing: the sweep follows an estimate
    };
    // Shortest break that gets a gap item.
    static constexpr qint64 kGapMinMs = 2000;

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
    bool found() const { return m_found; }
    QStringList lines() const;
    int currentIndex() const { return m_index; }
    QString previousLine() const { return lineText(m_index - 1); }
    QString currentLine() const { return lineText(m_index); }
    QString nextLine() const { return lineText(m_index + 1); }
    qint64 lineStart() const;
    qint64 lineEnd() const;
    QVariantList timeline() const { return m_timeline; }
    int globalOffset() const { return m_globalOffset; }
    void setGlobalOffset(int ms);
    int songOffset() const { return m_songOffset; }
    int offset() const { return m_globalOffset + m_songOffset; }
    bool hasSong() const { return !m_key.isEmpty(); }
    // This song's lyrics a bit later (+) or earlier (-); reset forgets the correction.
    Q_INVOKABLE void adjustSongOffset(int deltaMs);
    Q_INVOKABLE void resetSongOffset();
    // Forgets what was found for this song (the cache too) and asks lrclib.net again.
    Q_INVOKABLE void searchAgain();

    // LRC text → timed lines, sorted (several stamps on one line, [offset:], metadata tags and
    // junk are all handled).
    static QList<Line> parseLrc(const QString &lrc);
    // The line playing at `ms` (-1 before the first one).
    static int lineAt(const QList<Line> &lines, qint64 ms);
    // Timed lines → timeline: when each line's light starts and ends (word stamps when there are,
    // else an estimate from its length, so a line followed by a guitar solo doesn't light up over
    // the whole solo), and gap items for breaks of at least `gapMinMs`.
    static QList<Entry> buildTimeline(const QList<Line> &lines, qint64 lengthMs, qint64 gapMinMs = kGapMinMs);
    // How long singing a line takes, roughly (from its letters).
    static qint64 estimateMs(const QString &text);
    static QVariantList toVariant(const QList<Entry> &entries);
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
    void foundChanged();
    void linesChanged();
    void lineChanged();
    void offsetChanged();

private:
    QString lineText(int i) const { return i >= 0 && i < m_lines.size() ? m_lines.at(i).text : QString(); }
    void follow();          // what Media plays now → lookUp (debounced)
    void setStatus(const QString &s);
    void setLyrics(const QString &kind, const QString &text);
    void fetch(bool search);
    void cancel();
    void clear(const QString &status); // no song: "idle", or "loading" when the next one is about to be asked for
    void finished(QNetworkReply *reply, bool search);
    void store(const QString &ext, const QString &text);

    static Lyrics *s_instance;
    bool m_online = false;
    bool m_active = false;
    bool m_passive = false;
    QString m_status = QStringLiteral("off");
    bool m_found = false;
    QString m_cacheDir;
    QString m_api = QStringLiteral("https://lrclib.net");
    void loadSongOffset();

    QList<Line> m_lines;
    QVariantList m_timeline;
    int m_index = -1;
    qint64 m_position = 0;
    int m_globalOffset = 0;
    int m_songOffset = 0;
    // The song being looked up / shown.
    QString m_title, m_artist, m_album, m_key;
    qint64 m_length = 0;
    QTimer m_debounce;
    QNetworkAccessManager *m_nam = nullptr;
    QPointer<QNetworkReply> m_reply;
};
