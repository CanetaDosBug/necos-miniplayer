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

    // While on, the system says when something about the sound changed (stirred), so nobody has to
    // keep asking. Where it can't, listening() is false: ask now and then instead.
    void listen(bool on);
    bool listening() const;

signals:
    void changed();
    void stirred();
    void listeningChanged();

private:
    void publish(double volume, bool muted);
    struct Private;
    Private *d;
    double m_volume = 0.5;
    bool m_muted = false;
};
