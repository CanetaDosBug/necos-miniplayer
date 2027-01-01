// Windows: per-app volume through the app's audio session (what the volume mixer shows).
#include "appvolume.h"

#include <windows.h>
#include <audioclient.h>
#include <audiopolicy.h>
#include <mmdeviceapi.h>

#include <QFileInfo>
#include <functional>
#include <vector>

namespace {
QString processName(DWORD pid)
{
    QString out;
    if (HANDLE h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid)) {
        std::vector<wchar_t> path(32768); // (the longest a path can be)
        DWORD size = DWORD(path.size());
        if (QueryFullProcessImageNameW(h, 0, path.data(), &size))
            out = QFileInfo(QString::fromWCharArray(path.data(), int(size))).completeBaseName().toLower();
        CloseHandle(h);
    }
    return out;
}

// Calls fn for every audio session of the default output that belongs to the app.
int forEachSession(const QString &key, DWORD wantedPid, const std::function<bool(ISimpleAudioVolume *)> &fn)
{
    int count = 0;
    IMMDeviceEnumerator *enumerator = nullptr;
    if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator),
                                reinterpret_cast<void **>(&enumerator))))
        return 0;
    IMMDevice *device = nullptr;
    IAudioSessionManager2 *manager = nullptr;
    IAudioSessionEnumerator *sessions = nullptr;
    if (SUCCEEDED(enumerator->GetDefaultAudioEndpoint(eRender, eMultimedia, &device))
        && SUCCEEDED(device->Activate(__uuidof(IAudioSessionManager2), CLSCTX_ALL, nullptr, reinterpret_cast<void **>(&manager)))
        && SUCCEEDED(manager->GetSessionEnumerator(&sessions))) {
        int n = 0;
        sessions->GetCount(&n);
        for (int i = 0; i < n; ++i) {
            IAudioSessionControl *control = nullptr;
            if (FAILED(sessions->GetSession(i, &control)))
                continue;
            IAudioSessionControl2 *control2 = nullptr;
            if (SUCCEEDED(control->QueryInterface(__uuidof(IAudioSessionControl2), reinterpret_cast<void **>(&control2)))) {
                DWORD pid = 0;
                control2->GetProcessId(&pid);
                const QString name = pid ? processName(pid) : QString();
                if (pid && (pid == wantedPid || (!name.isEmpty() && (name.contains(key) || key.contains(name))))) {
                    ISimpleAudioVolume *volume = nullptr;
                    if (SUCCEEDED(control2->QueryInterface(__uuidof(ISimpleAudioVolume), reinterpret_cast<void **>(&volume)))) {
                        if (fn(volume))
                            ++count;
                        volume->Release();
                    }
                }
                control2->Release();
            }
            control->Release();
        }
    }
    if (sessions)
        sessions->Release();
    if (manager)
        manager->Release();
    if (device)
        device->Release();
    enumerator->Release();
    return count;
}
} // namespace

struct AppVolume::Private {};

AppVolume::AppVolume(QObject *parent)
    : QObject(parent)
    , d(new Private)
{
}

AppVolume::~AppVolume() { delete d; }

void AppVolume::setTarget(const QString &appKey, const QString &name, qint64 pid)
{
    m_key = appKey;
    m_name = name;
    m_pid = pid;
    refresh();
}

void AppVolume::refresh()
{
    if (m_key.isEmpty()) {
        publish(false, m_volume, false);
        return;
    }
    double sum = 0;
    bool allMuted = true;
    const int n = forEachSession(m_key, DWORD(m_pid), [&](ISimpleAudioVolume *v) {
        float level = 1;
        BOOL mute = FALSE;
        if (FAILED(v->GetMasterVolume(&level)) || FAILED(v->GetMute(&mute)))
            return false;
        sum += level;
        allMuted = allMuted && mute;
        return true;
    });
    publish(n > 0, n ? sum / n : m_volume, n > 0 && allMuted);
}

void AppVolume::changeVolume(double delta)
{
    refresh();
    if (m_available)
        setVolume(m_volume + delta);
    else
        emit noStream(delta);
}

void AppVolume::setVolume(double v)
{
    v = qBound(0.0, v, 1.0);
    const int n = forEachSession(m_key, DWORD(m_pid), [v](ISimpleAudioVolume *s) { return SUCCEEDED(s->SetMasterVolume(float(v), nullptr)); });
    publish(n > 0, n ? v : m_volume, m_muted);
}

void AppVolume::toggleMute()
{
    const bool mute = !m_muted;
    const int n = forEachSession(m_key, DWORD(m_pid), [mute](ISimpleAudioVolume *s) { return SUCCEEDED(s->SetMute(mute, nullptr)); });
    publish(n > 0, m_volume, n ? mute : m_muted);
}

void AppVolume::publish(bool available, double volume, bool muted)
{
    if (available == m_available && qFuzzyCompare(volume + 1, m_volume + 1) && muted == m_muted)
        return;
    m_available = available;
    m_volume = volume;
    m_muted = muted;
    emit changed();
}
