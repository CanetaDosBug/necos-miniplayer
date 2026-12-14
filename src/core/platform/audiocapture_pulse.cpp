// Linux: records the monitor of the default sink (works with PulseAudio and PipeWire).
#include "audiocapture.h"

#include <QByteArray>
#include <pulse/error.h>
#include <pulse/simple.h>

namespace {
const char *sourceFromEnv()
{
    static const QByteArray env = qgetenv("NECO_AUDIO_SOURCE");
    return env.isEmpty() ? "@DEFAULT_MONITOR@" : env.constData();
}

class PulseCapture : public AudioCapture
{
public:
    ~PulseCapture() override
    {
        if (m_pa)
            pa_simple_free(m_pa);
    }
    bool open(QString *error) override
    {
        pa_sample_spec spec{PA_SAMPLE_FLOAT32NE, uint32_t(kRate), 1};
        pa_buffer_attr attr{};
        attr.maxlength = uint32_t(-1);
        attr.fragsize = uint32_t(kRate / 60 * sizeof(float)); // low latency: ~1 frame at 60 fps
        int err = 0;
        m_pa = pa_simple_new(nullptr, "Neco's Miniplayer", PA_STREAM_RECORD, sourceFromEnv(), "visualizer", &spec, nullptr, &attr, &err);
        if (!m_pa && error)
            *error = QString::fromUtf8(pa_strerror(err));
        return m_pa != nullptr;
    }
    int sampleRate() const override { return kRate; }
    bool read(std::vector<float> &out, int frames, const std::atomic<bool> &) override
    {
        out.resize(size_t(frames));
        int err = 0;
        return m_pa && pa_simple_read(m_pa, out.data(), out.size() * sizeof(float), &err) >= 0;
    }
    QString sourceName() const override { return QString::fromLatin1(sourceFromEnv()); }

private:
    static constexpr int kRate = 44100;
    pa_simple *m_pa = nullptr;
};
} // namespace

std::unique_ptr<AudioCapture> createAudioCapture()
{
    return std::make_unique<PulseCapture>();
}
