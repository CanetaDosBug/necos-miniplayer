// Platforms without a media integration yet (e.g. macOS): the app runs, showing "nothing playing".
#include "mediabackend.h"
#include "systemvolume.h"

MediaBackend *createMediaBackend(QObject *) { return nullptr; }

struct SystemVolume::Private {};
SystemVolume::SystemVolume(QObject *parent) : QObject(parent), d(new Private) {}
SystemVolume::~SystemVolume() { delete d; }
bool SystemVolume::available() const { return false; }
void SystemVolume::listen(bool) {}
bool SystemVolume::listening() const { return false; }
void SystemVolume::publish(double volume, bool muted)
{
    m_volume = volume;
    m_muted = muted;
    emit changed();
}
void SystemVolume::refresh() {}
void SystemVolume::changeVolume(double delta) { setVolume(m_volume + delta); }
void SystemVolume::setVolume(double v) { publish(qBound(0.0, v, 1.0), m_muted); }
void SystemVolume::toggleMute() { publish(m_volume, !m_muted); }

#include "appvolume.h"

struct AppVolume::Private {};
AppVolume::AppVolume(QObject *parent) : QObject(parent), d(new Private) {}
AppVolume::~AppVolume() { delete d; }
void AppVolume::setTarget(const QString &appKey, const QString &name, qint64 pid)
{
    m_key = appKey;
    m_name = name;
    m_pid = pid;
}
void AppVolume::refresh() {}
void AppVolume::changeVolume(double delta) { emit noStream(delta); }
void AppVolume::setVolume(double) {}
void AppVolume::toggleMute() {}
void AppVolume::publish(bool available, double volume, bool muted)
{
    m_available = available;
    m_volume = volume;
    m_muted = muted;
    emit changed();
}
