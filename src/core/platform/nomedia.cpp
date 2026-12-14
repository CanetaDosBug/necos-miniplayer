// Platforms without a media integration yet (e.g. macOS): the app runs, showing "nothing playing".
#include "mediabackend.h"
#include "systemvolume.h"

MediaBackend *createMediaBackend(QObject *) { return nullptr; }

struct SystemVolume::Private {};
SystemVolume::SystemVolume(QObject *parent) : QObject(parent), d(new Private) {}
SystemVolume::~SystemVolume() { delete d; }
bool SystemVolume::available() const { return false; }
void SystemVolume::publish(double volume, bool muted)
{
    m_volume = volume;
    m_muted = muted;
    emit changed();
}
void SystemVolume::refresh() {}
void SystemVolume::setVolume(double v) { publish(qBound(0.0, v, 1.0), m_muted); }
void SystemVolume::toggleMute() { publish(m_volume, !m_muted); }
