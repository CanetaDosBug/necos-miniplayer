// Windows: WASAPI loopback capture of the default output device.
#include "audiocapture.h"

#include <windows.h>
#include <audioclient.h>
#include <mmdeviceapi.h>
#include <mmreg.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <string>
#include <thread>

namespace {
template<typename T>
void release(T *&p)
{
    if (p) {
        p->Release();
        p = nullptr;
    }
}

class WasapiCapture : public AudioCapture
{
public:
    ~WasapiCapture() override { close(); }

    bool open(QString *error) override
    {
        close();
        m_comInit = SUCCEEDED(CoInitializeEx(nullptr, COINIT_MULTITHREADED));
        auto fail = [&](const char *what) {
            if (error)
                *error = QString::fromLatin1(what);
            close();
            return false;
        };
        if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator),
                                    reinterpret_cast<void **>(&m_enumerator))))
            return fail("MMDeviceEnumerator unavailable");
        if (FAILED(m_enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &m_device)))
            return fail("no default output device");
        m_id = idOf(m_device);
        m_looked = std::chrono::steady_clock::now();
        if (FAILED(m_device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, reinterpret_cast<void **>(&m_client))))
            return fail("IAudioClient unavailable");
        if (FAILED(m_client->GetMixFormat(&m_format)))
            return fail("GetMixFormat failed");
        const REFERENCE_TIME bufferDuration = 200000; // 20 ms
        if (FAILED(m_client->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK, bufferDuration, 0, m_format, nullptr)))
            return fail("loopback initialization failed");
        if (FAILED(m_client->GetService(__uuidof(IAudioCaptureClient), reinterpret_cast<void **>(&m_capture))))
            return fail("IAudioCaptureClient unavailable");

        m_channels = qMax<int>(1, m_format->nChannels);
        m_rate = int(m_format->nSamplesPerSec);
        m_bits = m_format->wBitsPerSample;
        m_float = m_format->wFormatTag == WAVE_FORMAT_IEEE_FLOAT;
        if (m_format->wFormatTag == WAVE_FORMAT_EXTENSIBLE) {
            const auto *ext = reinterpret_cast<const WAVEFORMATEXTENSIBLE *>(m_format);
            m_float = ext->SubFormat.Data1 == 0x00000003; // KSDATAFORMAT_SUBTYPE_IEEE_FLOAT
            m_bits = ext->Format.wBitsPerSample;
        }
        if (FAILED(m_client->Start()))
            return fail("Start failed");
        return true;
    }

    int sampleRate() const override { return m_rate; }
    QString sourceName() const override { return QStringLiteral("WASAPI loopback"); }

    bool read(std::vector<float> &out, int frames, const std::atomic<bool> &stop) override
    {
        out.clear();
        if (outputChanged())
            return false;
        out.reserve(size_t(frames));
        // Loopback delivers nothing while the system is silent: pad with zeros in real time.
        auto started = std::chrono::steady_clock::now();
        const auto budget = std::chrono::microseconds(qint64(frames) * 1000000 / qMax(1, m_rate));
        float left = 0.f, right = 0.f;
        auto finish = [&] {
            const float n = float(std::max<size_t>(1, out.size()));
            m_left = std::sqrt(left / n);
            m_right = std::sqrt(right / n);
        };
        while (int(out.size()) < frames && !stop) {
            UINT32 packet = 0;
            if (FAILED(m_capture->GetNextPacketSize(&packet)))
                return false; // device changed / unplugged
            if (packet == 0) {
                if (std::chrono::steady_clock::now() - started >= budget) {
                    out.resize(size_t(frames), 0.f);
                    finish();
                    return true;
                }
                std::this_thread::sleep_for(std::chrono::milliseconds(3));
                continue;
            }
            BYTE *data = nullptr;
            UINT32 count = 0;
            DWORD flags = 0;
            if (FAILED(m_capture->GetBuffer(&data, &count, &flags, nullptr, nullptr)))
                return false;
            const bool silent = flags & AUDCLNT_BUFFERFLAGS_SILENT;
            for (UINT32 i = 0; i < count; ++i) {
                float mono = 0.f;
                if (!silent) {
                    for (int c = 0; c < m_channels; ++c)
                        mono += sample(data, i * m_channels + c);
                    mono /= float(m_channels);
                    // (the two front speakers come first)
                    const float l = sample(data, i * m_channels), r = sample(data, i * m_channels + (m_channels > 1 ? 1 : 0));
                    left += l * l;
                    right += r * r;
                }
                out.push_back(mono);
            }
            m_capture->ReleaseBuffer(count);
            started = std::chrono::steady_clock::now();
        }
        finish(); // (the last packet may bring a little more than was asked for: a gap would sound like a click to the bars)
        return true;
    }

    bool sides(float *left, float *right) const override
    {
        *left = m_left;
        *right = m_right;
        return true;
    }

private:
    static std::wstring idOf(IMMDevice *device)
    {
        std::wstring id;
        LPWSTR text = nullptr;
        if (SUCCEEDED(device->GetId(&text)) && text) {
            id = text;
            CoTaskMemFree(text);
        }
        return id;
    }

    // Headphones plugged in, or another output picked: what was open would stay silent from now on.
    bool outputChanged()
    {
        const auto now = std::chrono::steady_clock::now();
        if (now - m_looked < std::chrono::seconds(1))
            return false;
        m_looked = now;
        IMMDevice *device = nullptr;
        if (FAILED(m_enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device)))
            return false; // (none right now)
        const std::wstring id = idOf(device);
        release(device);
        return !id.empty() && !m_id.empty() && id != m_id;
    }

    float sample(const BYTE *data, UINT32 index) const
    {
        if (m_float && m_bits == 32)
            return reinterpret_cast<const float *>(data)[index];
        if (m_bits == 16)
            return reinterpret_cast<const qint16 *>(data)[index] / 32768.f;
        if (m_bits == 32)
            return float(reinterpret_cast<const qint32 *>(data)[index] / 2147483648.0);
        if (m_bits == 24) {
            const BYTE *p = data + index * 3;
            const qint32 v = (qint32(p[2]) << 24 | qint32(p[1]) << 16 | qint32(p[0]) << 8) >> 8;
            return v / 8388608.f;
        }
        return 0.f;
    }

    void close()
    {
        if (m_client)
            m_client->Stop();
        release(m_capture);
        release(m_client);
        release(m_device);
        release(m_enumerator);
        if (m_format) {
            CoTaskMemFree(m_format);
            m_format = nullptr;
        }
        if (m_comInit) {
            CoUninitialize();
            m_comInit = false;
        }
    }

    IMMDeviceEnumerator *m_enumerator = nullptr;
    IMMDevice *m_device = nullptr;
    std::wstring m_id;
    std::chrono::steady_clock::time_point m_looked;
    IAudioClient *m_client = nullptr;
    IAudioCaptureClient *m_capture = nullptr;
    WAVEFORMATEX *m_format = nullptr;
    bool m_comInit = false;
    bool m_float = true;
    int m_bits = 32;
    int m_channels = 2;
    int m_rate = 48000;
    float m_left = 0.f, m_right = 0.f;
};
} // namespace

std::unique_ptr<AudioCapture> createAudioCapture()
{
    return std::make_unique<WasapiCapture>();
}
