#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QQmlEngine;

// "Share what's playing with streaming apps": keeps two small files up to date with the song,
// for OBS and friends — now-playing.txt ("Artist — Title", for a Text source) and
// now-playing.json (everything, for widgets and scripts). Off by default.
class StreamShare : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Streaming)
    QML_SINGLETON
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(QString folder READ folder NOTIFY folderChanged)

public:
    struct Song {
        QString title, artist, album, artUrl, player;
        qint64 positionMs = 0, lengthMs = 0;
        bool playing = false;
    };

    // No default argument on purpose (see MediaController).
    explicit StreamShare(QObject *parent);
    ~StreamShare() override;
    static StreamShare *instance() { return s_instance; }
    static StreamShare *create(QQmlEngine *, QJSEngine *);

    bool enabled() const { return m_enabled; }
    void setEnabled(bool on);
    QString folder() const { return m_folder; }
    static QString defaultFolder();
    Q_INVOKABLE void setFolder(const QString &path); // "" = back to the default
    Q_INVOKABLE void openFolder() const;

    // The two files' contents, and writing them (each one all at once: a reader never sees half
    // a file). false = the folder can't be written.
    static QString textFor(const Song &song);
    static QByteArray jsonFor(const Song &song);
    static bool write(const QString &folder, const Song &song, bool withText = true);
    // For --snapshot and --render: the setting can be shown, but the files are never touched (a
    // player running next to it keeps them).
    void setPassive();

signals:
    void enabledChanged();
    void folderChanged();

private:
    void update(); // what Media plays now → the files
    void clear(const QString &folder); // the files say nothing is playing

    static StreamShare *s_instance;
    bool m_enabled = false;
    bool m_passive = false;
    QString m_folder;
    QString m_lastText; // what the .txt says (a pause doesn't rewrite it)
    int m_retries = 0;
    QTimer m_debounce;
};
