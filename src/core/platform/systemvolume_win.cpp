// Windows: Core Audio endpoint volume of the default output device.
#include "systemvolume.h"

#include <windows.h>
#include <endpointvolume.h>
#include <mmdeviceapi.h>

namespace {
// The default device can change at any time (headphones plugged in), so ask for it every time.
IAudioEndpointVolume *endpoint()
{
    IMMDeviceEnumerator *enumerator = nullptr;
    if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator),
                                reinterpret_cast<void **>(&enumerator))))
        return nullptr;
    IMMDevice *device = nullptr;
    IAudioEndpointVolume *volume = nullptr;
    if (SUCCEEDED(enumerator->GetDefaultAudioEndpoint(eRender, eMultimedia, &device))) {
        device->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_ALL, nullptr, reinterpret_cast<void **>(&volume));
        device->Release();
    }
    enumerator->Release();
    return volume;
}
} // namespace

struct SystemVolume::Private {};

SystemVolume::SystemVolume(QObject *parent)
    : QObject(parent)
    , d(new Private)
{
}

SystemVolume::~SystemVolume() { delete d; }

bool SystemVolume::available() const
{
    if (auto *v = endpoint()) {
        v->Release();
        return true;
    }
    return false;
}
void SystemVolume::listen(bool) {} // asking is cheap here
bool SystemVolume::listening() const { return false; }

void SystemVolume::publish(double volume, bool muted)
{
    volume = qBound(0.0, volume, 1.0);
    if (qFuzzyCompare(volume + 1, m_volume + 1) && muted == m_muted)
        return;
    m_volume = volume;
    m_muted = muted;
    emit changed();
}

void SystemVolume::refresh()
{
    if (IAudioEndpointVolume *v = endpoint()) {
        float level = 0;
        BOOL mute = FALSE;
        const bool ok = SUCCEEDED(v->GetMasterVolumeLevelScalar(&level)) && SUCCEEDED(v->GetMute(&mute));
        v->Release();
        if (ok)
            publish(level, mute);
    }
}

void SystemVolume::changeVolume(double delta)
{
    // Read and change the same device, even if headphones were just plugged in.
    if (IAudioEndpointVolume *v = endpoint()) {
        float level = 0;
        if (SUCCEEDED(v->GetMasterVolumeLevelScalar(&level))) {
            const double value = qBound(0.0, level + delta, 1.0);
            if (SUCCEEDED(v->SetMasterVolumeLevelScalar(float(value), nullptr)))
                publish(value, m_muted);
        }
        v->Release();
    }
}

void SystemVolume::setVolume(double value)
{
    value = qBound(0.0, value, 1.0);
    if (IAudioEndpointVolume *v = endpoint()) {
        const bool ok = SUCCEEDED(v->SetMasterVolumeLevelScalar(float(value), nullptr));
        v->Release();
        if (ok)
            publish(value, m_muted);
    }
}

void SystemVolume::toggleMute()
{
    if (IAudioEndpointVolume *v = endpoint()) {
        BOOL mute = FALSE;
        const bool ok = SUCCEEDED(v->GetMute(&mute)) && SUCCEEDED(v->SetMute(!mute, nullptr));
        v->Release();
        if (ok)
            publish(m_volume, !mute);
    }
}
