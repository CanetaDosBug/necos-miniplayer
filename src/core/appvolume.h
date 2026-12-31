#pragma once

#include <QObject>
#include <QString>

// Volume of ONE app (e.g. only Spotify, or only the browser playing music), not the whole system.
// Linux: the app's PipeWire/PulseAudio streams. Windows: its audio session (like the volume mixer).
class AppVolume : public QObject
{
    Q_OBJECT
public:
    explicit AppVolume(QObject *parent);
    ~AppVolume() override;

    // Which app to follow: its key ("spotify", "brave"…), display name and process id (if known).
    void setTarget(const QString &appKey, const QString &name, qint64 pid);
    bool available() const { return m_available; } // a stream of that app was found
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }

    void refresh();
    void changeVolume(double delta);
    void setVolume(double v); // 0..1
    void toggleMute();

signals:
    void changed();
    void noStream(double delta);

private:
    void publish(bool available, double volume, bool muted);
    struct Private;
    Private *d;
    QString m_key;
    QString m_name;
    qint64 m_pid = 0;
    bool m_available = false;
    double m_volume = 1.0;
    bool m_muted = false;
};
