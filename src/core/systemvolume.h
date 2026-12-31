#pragma once

#include <QObject>

// Master volume of the default output device. Spotify and browsers ignore per-app volume over
// MPRIS/SMTC, so the volume controls in skins drive the system volume instead.
class SystemVolume : public QObject
{
    Q_OBJECT
public:
    explicit SystemVolume(QObject *parent);
    ~SystemVolume() override;

    bool available() const;
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }

    void refresh();             // async on Linux, immediate on Windows
    void changeVolume(double delta);
    void setVolume(double v);   // 0..1
    void toggleMute();

signals:
    void changed();

private:
    void publish(double volume, bool muted);
    struct Private;
    Private *d;
    double m_volume = 0.5;
    bool m_muted = false;
};
