#include "audioanalyzer.h"

#include <QElapsedTimer>
#include <QJSEngine>
#include <QMetaObject>
#include <QSettings>
#include <algorithm>
#include <cmath>
#include <mutex>
#include <utility>

#include "audiocapture.h"

// ---------------------------------------------------------------------------------------------
// DSP

namespace AudioDsp {
namespace {
constexpr float kMinFreq = 40.f;
constexpr float kMaxFreq = 16000.f;
} // namespace

void fft(std::vector<std::complex<float>> &a)
{
    const size_t n = a.size();
    for (size_t i = 1, j = 0; i < n; ++i) {
        size_t bit = n >> 1;
        for (; j & bit; bit >>= 1)
            j ^= bit;
        j ^= bit;
        if (i < j)
            std::swap(a[i], a[j]);
    }
    for (size_t len = 2; len <= n; len <<= 1) {
        const float ang = -2.f * float(M_PI) / float(len);
        const std::complex<float> wl(std::cos(ang), std::sin(ang));
        for (size_t i = 0; i < n; i += len) {
            std::complex<float> w(1.f, 0.f);
            for (size_t j = 0; j < len / 2; ++j) {
                const auto u = a[i + j];
                const auto v = a[i + j + len / 2] * w;
                a[i + j] = u + v;
                a[i + j + len / 2] = u - v;
                w *= wl;
            }
        }
    }
}

float bandFreq(int i)
{
    return kMinFreq * std::pow(kMaxFreq / kMinFreq, float(i) / kBands);
}

Frame analyze(const std::vector<float> &ring, size_t head, double sensitivity, int sampleRate)
{
    const size_t n = ring.size();
    std::vector<std::complex<float>> buf(n);
    for (size_t i = 0; i < n; ++i) {
        const float w = 0.5f - 0.5f * std::cos(2.f * float(M_PI) * i / (n - 1));
        buf[i] = ring[(head + i) % n] * w;
    }
    fft(buf);

    const float binHz = float(sampleRate) / n;
    std::vector<float> mag(n / 2);
    for (size_t k = 0; k < n / 2; ++k)
        mag[k] = std::abs(buf[k]) * 4.f / n; // Hann window compensation: a sine of amplitude A → ~A

    const float gainDb = 20.f * std::log10(float(std::max(0.05, sensitivity)));
    Frame r;
    r.bands.resize(kBands);
    for (int i = 0; i < kBands; ++i) {
        const float lo = bandFreq(i), hi = bandFreq(i + 1);
        const float centre = std::sqrt(lo * hi);
        float m = 0.f;
        if (hi - lo < 2.f * binHz) {
            // Band narrower than the FFT resolution (bass): interpolate at the band centre,
            // otherwise neighbouring bands would share a bin and the peak would "slide".
            const float pos = centre / binHz;
            const int k0 = std::clamp(int(pos), 1, int(mag.size()) - 2);
            const float t = std::clamp(pos - k0, 0.f, 1.f);
            m = mag[k0] * (1.f - t) + mag[k0 + 1] * t;
        } else {
            const int kLo = std::max(1, int(std::ceil(lo / binHz))), kHi = std::max(kLo, int(hi / binHz));
            for (int k = kLo; k <= kHi && k < int(mag.size()); ++k)
                m = std::max(m, mag[k]);
        }
        // +3 dB/octave: music has less energy up high; this keeps the picture balanced.
        const float db = 20.f * std::log10(m + 1e-9f) + 3.f * std::log2(centre / 1000.f) + gainDb;
        r.bands[i] = std::clamp((db + 70.f) / 60.f, 0.f, 1.f);
    }

    // Average pulled towards the peak: a lone hi-hat still moves "treble", spread-out noise doesn't dominate.
    auto range = [&](float f0, float f1) {
        float s = 0.f, mx = 0.f;
        int c = 0;
        for (int i = 0; i < kBands; ++i) {
            const float f = std::sqrt(bandFreq(i) * bandFreq(i + 1));
            if (f >= f0 && f < f1) {
                s += r.bands[i];
                mx = std::max(mx, r.bands[i]);
                ++c;
            }
        }
        return c ? 0.55f * (s / c) + 0.45f * mx : 0.f;
    };
    r.bass = range(0.f, 160.f);
    r.mid = range(160.f, 2000.f);
    r.treble = range(2000.f, 20000.f);

    r.bassEnergy = 0.f;
    for (int k = std::max(1, int(30 / binHz)); k <= int(160 / binHz); ++k)
        r.bassEnergy += mag[k] * mag[k];

    const size_t recent = std::min<size_t>(1024, n);
    float rms = 0.f;
    for (size_t i = n - recent; i < n; ++i) {
        const float s = ring[(head + i) % n];
        rms += s * s;
    }
    rms = std::sqrt(rms / recent);
    r.level = std::clamp((20.f * std::log10(rms + 1e-9f) + gainDb + 50.f) / 50.f, 0.f, 1.f);

    r.wave.resize(kWave);
    for (int i = 0; i < kWave; ++i)
        r.wave[i] = std::clamp(ring[(head + n - recent + i * recent / kWave) % n] * 2.f * float(sensitivity), -1.f, 1.f);
    return r;
}
} // namespace AudioDsp

void BeatDetector::reset(int fps)
{
    m_fps = std::max(1, fps);
    m_hist.assign(size_t(m_fps), 0.f);
    m_idx = m_filled = 0;
    m_sinceBeat = 1000;
}

bool BeatDetector::feed(float e, double *strength)
{
    if (m_hist.empty())
        reset(m_fps);
    float mean = 0.f;
    for (float v : m_hist)
        mean += v;
    mean /= float(std::max<size_t>(1, m_filled));
    m_hist[m_idx++ % m_hist.size()] = e;
    m_filled = std::min(m_filled + 1, m_hist.size());
    ++m_sinceBeat;

    // Needs ~1/4 s of history, real energy and a short gap between beats.
    if (m_filled < m_hist.size() / 4 || e < 1e-5f || e < mean * 1.45f || m_sinceBeat <= m_fps / 5)
        return false;
    m_sinceBeat = 0;
    if (strength)
        *strength = std::clamp(double(e / (mean + 1e-9f)) / 3.0, 0.4, 1.0);
    return true;
}

double VuNeedle::step(double target, double seconds)
{
    // A damped spring, in steps small enough to be exact.
    constexpr double kPull = 13.5, kDamping = 0.81;
    seconds = std::min(seconds, 0.25);
    const int steps = std::max(1, int(std::ceil(seconds / 0.002)));
    const double dt = seconds / steps;
    for (int i = 0; i < steps; ++i) {
        m_speed += (kPull * kPull * (target - m_place) - 2 * kDamping * kPull * m_speed) * dt;
        m_place += m_speed * dt;
        if (m_place < 0 || m_place > 1) { // the pins at both ends
            m_place = std::clamp(m_place, 0.0, 1.0);
            m_speed = 0;
        }
    }
    return m_place;
}

void VuScale::follow(double loudest, double seconds)
{
    constexpr double kSilence = 0.0005; // (-66 dB: between songs the scale stays where it was)
    if (loudest < kSilence)
        return;
    if (m_zero <= 0)
        m_zero = loudest * 1.4; // the first sound: near its place right away
    m_zero += (loudest - m_zero) * (1 - std::exp(-seconds / (loudest > m_zero ? 0.4 : 20.0)));
}

double VuScale::place(double loudness) const
{
    constexpr double kFaintest = 0.004; // (-48 dB: quieter than that is noise, not music)
    return std::min(1.0, 0.7071 * loudness / std::max(m_zero, kFaintest));
}

// ---------------------------------------------------------------------------------------------
// Capture

namespace {
// FPS-independent smoothing: "how far per frame" at 60 fps converted to the current fps.
float rateFor(float per60, int fps) { return 1.f - std::pow(1.f - per60, 60.f / float(fps)); }

AudioAnalyzer::CaptureFactory &captureFactory()
{
    static AudioAnalyzer::CaptureFactory factory;
    return factory;
}

std::unique_ptr<AudioCapture> makeCapture() { return captureFactory() ? captureFactory()() : createAudioCapture(); }

} // namespace

// A stalled sound server can keep even open() waiting. Each run owns its device until
// it returns. Only posting to the analyzer needs to finish before the analyzer can go.
struct AudioAnalyzer::Capture {
    std::atomic<bool> stop{false};
    std::atomic<bool> done{false};
    std::atomic<bool> framePending{false};
    std::atomic<double> sensitivity{1.0};
    std::mutex mutex;
    AudioAnalyzer *owner = nullptr;
};

AudioAnalyzer *AudioAnalyzer::s_instance = nullptr;

AudioAnalyzer *AudioAnalyzer::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new AudioAnalyzer(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

AudioAnalyzer::AudioAnalyzer(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_fps = std::clamp(s.value(QStringLiteral("audio/fps"), 60).toInt(), 15, 120);
    m_sensitivity = std::clamp(s.value(QStringLiteral("audio/sensitivity"), 1.0).toDouble(), 0.2, 4.0);
    m_canCapture = makeCapture() != nullptr;
    m_captureAvailable = m_canCapture;
    m_beats.reset(m_fps);
    connect(&m_simTimer, &QTimer::timeout, this, &AudioAnalyzer::simulateStep);
    m_startAgain.setSingleShot(true);
    connect(&m_startAgain, &QTimer::timeout, this, &AudioAnalyzer::updateRunning);
    m_decayTimer.setInterval(16);
    connect(&m_decayTimer, &QTimer::timeout, this, &AudioAnalyzer::decayStep);
}

AudioAnalyzer::~AudioAnalyzer()
{
    const auto run = m_capture;
    stopCapture();
    // The app is closing: let the device be put away, but don't wait for one that hangs.
    const auto limit = std::chrono::steady_clock::now() + std::chrono::milliseconds(150);
    while (run && !run->done && std::chrono::steady_clock::now() < limit)
        std::this_thread::sleep_for(std::chrono::milliseconds(5));
    if (s_instance == this)
        s_instance = nullptr;
}

void AudioAnalyzer::setCaptureFactory(CaptureFactory factory) { captureFactory() = std::move(factory); }

void AudioAnalyzer::setActive(bool on)
{
    if (m_active == on)
        return;
    m_active = on;
    emit activeChanged();
    updateRunning();
}

void AudioAnalyzer::setSimulate(bool on)
{
    if (m_simulate == on)
        return;
    m_simulate = on;
    m_vuScale = VuScale(); // (another sound, as loud as it likes)
    emit simulateChanged();
    updateRunning();
}

void AudioAnalyzer::setFps(int fps)
{
    fps = std::clamp(fps, 15, 120);
    if (fps == m_fps)
        return;
    m_fps = fps;
    QSettings().setValue(QStringLiteral("audio/fps"), fps);
    m_beats.reset(fps);
    emit fpsChanged();
    if (m_capture || m_simTimer.isActive()) {
        stopCapture();
        m_simTimer.stop();
        updateRunning();
    }
}

void AudioAnalyzer::setSensitivity(double s)
{
    s = std::clamp(s, 0.2, 4.0);
    if (qFuzzyCompare(s, double(m_sensitivity)))
        return;
    m_sensitivity = s;
    if (m_capture)
        m_capture->sensitivity = s;
    QSettings().setValue(QStringLiteral("audio/sensitivity"), s);
    emit sensitivityChanged();
}

void AudioAnalyzer::updateRunning()
{
    // While the capture can't be opened, the simulation stands in and the capture thread keeps
    // trying in the background: whatever it was (the sound server restarting, not up yet at
    // login), the real music comes back by itself.
    const bool wantSim = m_active && (m_simulate || !m_captureAvailable);
    const bool wantCapture = m_active && !m_simulate && m_canCapture;

    if (wantSim && !m_simTimer.isActive())
        m_simTimer.start(1000 / m_fps);
    else if (!wantSim)
        m_simTimer.stop();

    if (wantCapture && !m_capture)
        startCapture();
    else if (!wantCapture)
        stopCapture();

    if (!m_active) {
        m_decayTimer.start(); // glide to rest
    } else {
        m_decayTimer.stop();
    }
}

void AudioAnalyzer::decayStep()
{
    bool resting = true;
    for (float &b : m_bands) {
        b *= 0.82f;
        if (b < 0.004f)
            b = 0.f;
        resting = resting && b == 0.f;
    }
    for (float &w : m_wave)
        w *= 0.7f;
    auto decay = [&](double &v) {
        v *= 0.8;
        if (v < 0.004)
            v = 0;
        resting = resting && v == 0;
    };
    decay(m_bass);
    decay(m_mid);
    decay(m_treble);
    decay(m_level);
    decay(m_beat);
    for (VuNeedle *n : {&m_needle, &m_needleLeft, &m_needleRight}) {
        if (n->step(0, m_decayTimer.interval() / 1000.0) < 0.002)
            *n = VuNeedle();
        resting = resting && n->place() == 0;
    }
    if (resting) {
        std::fill(m_wave.begin(), m_wave.end(), 0.f);
        m_decayTimer.stop();
    }
    emit frame();
}

void AudioAnalyzer::startCapture()
{
    // A run that was stopped while the sound server hangs only ends when the server answers. Until
    // then a few of them are enough: more would each hold one more thread.
    m_stopped.erase(std::remove_if(m_stopped.begin(), m_stopped.end(), [](const auto &run) { return run->done.load(); }), m_stopped.end());
    if (m_stopped.size() >= 4) {
        m_startAgain.start(m_retryMs);
        return;
    }
    m_capture = std::make_shared<Capture>();
    m_capture->owner = this;
    m_capture->sensitivity = m_sensitivity;
    std::thread([run = m_capture, fps = m_fps, retryMs = m_retryMs, factory = captureFactory()] {
        captureLoop(run, fps, retryMs, factory);
        run->done = true;
    }).detach();
}

void AudioAnalyzer::stopCapture()
{
    m_startAgain.stop();
    if (auto run = std::move(m_capture)) {
        std::lock_guard lock(run->mutex);
        run->stop = true;
        run->owner = nullptr;
        m_stopped.push_back(run);
    }
}

void AudioAnalyzer::captureLoop(std::shared_ptr<Capture> run, int fps, int retryMs, CaptureFactory factory)
{
    std::vector<float> ring(AudioDsp::kFftSize, 0.f), chunk;
    size_t head = 0;
    auto post = [&run](auto fn) {
        std::lock_guard lock(run->mutex);
        if (auto *owner = run->owner) {
            QMetaObject::invokeMethod(owner, [owner, run, fn = std::move(fn)]() mutable {
                if (!run->stop) // a new run may already be playing
                    fn(owner);
            }, Qt::QueuedConnection);
        }
    };
    auto report = [&post](bool ok) { post([ok](AudioAnalyzer *a) { a->setCaptureAvailable(ok); }); };
    bool warned = false;

    while (!run->stop) {
        auto capture = factory ? factory() : createAudioCapture();
        QString error;
        if (!capture || !capture->open(&error)) {
            if (run->stop)
                return;
            if (!warned)
                qWarning("Audio capture unavailable (will keep trying): %s", qPrintable(error));
            warned = true;
            report(false);
            for (int waited = 0; waited < retryMs && !run->stop; waited += 20)
                std::this_thread::sleep_for(std::chrono::milliseconds(20));
            continue;
        }
        report(true);
        const int rate = capture->sampleRate();
        const int hop = std::max(64, rate / fps);

        // Several seconds of pure digital silence while music plays usually means the default
        // output changed (headphones ↔ speakers): reopen so we follow the new device.
        int silentReads = 0;
        const int reconnectAfter = fps * 4;
        while (!run->stop) {
            if (!capture->read(chunk, hop, run->stop) || run->stop)
                break;
            bool allZero = true;
            float sum = 0.f;
            for (float s : chunk) {
                ring[head] = s;
                head = (head + 1) % ring.size();
                allZero = allZero && s == 0.f;
                sum += s * s;
            }
            silentReads = allZero ? silentReads + 1 : 0;
            // Keep reading the device while the UI is busy, without queuing a history of frames.
            if (run->framePending.exchange(true)) {
                if (silentReads > reconnectAfter)
                    break;
                continue;
            }
            AudioDsp::Frame f = AudioDsp::analyze(ring, head, run->sensitivity, rate);
            if (!capture->sides(&f.left, &f.right))
                f.left = f.right = std::sqrt(sum / float(std::max<size_t>(1, chunk.size())));
            post([run, f = std::move(f)](AudioAnalyzer *a) mutable {
                run->framePending = false;
                a->publish(std::move(f));
            });
            if (silentReads > reconnectAfter)
                break;
        }
        capture.reset();
        for (int i = 0; i < 10 && !run->stop; ++i)
            std::this_thread::sleep_for(std::chrono::milliseconds(20));
    }
}

void AudioAnalyzer::setCaptureAvailable(bool ok)
{
    if (ok == m_captureAvailable)
        return;
    m_captureAvailable = ok;
    m_vuScale = VuScale();
    emit captureAvailableChanged();
    updateRunning();
}

QVariantMap AudioAnalyzer::probe(int ms)
{
    QVariantMap out;
    auto capture = makeCapture();
    QString error;
    if (!capture || !capture->open(&error)) {
        out.insert(QStringLiteral("ok"), false);
        out.insert(QStringLiteral("error"), capture ? error : QStringLiteral("not supported on this platform"));
        return out;
    }
    out.insert(QStringLiteral("source"), capture->sourceName());
    std::vector<float> buf;
    std::atomic<bool> stop{false};
    float peak = 0.f;
    double sum = 0;
    size_t count = 0;
    QElapsedTimer t;
    t.start();
    while (t.elapsed() < ms) {
        if (!capture->read(buf, capture->sampleRate() / 20, stop)) {
            out.insert(QStringLiteral("ok"), false);
            out.insert(QStringLiteral("error"), QStringLiteral("audio capture interrupted"));
            return out;
        }
        for (float s : buf) {
            peak = std::max(peak, std::abs(s));
            sum += double(s) * s;
        }
        count += buf.size();
    }
    out.insert(QStringLiteral("ok"), true);
    out.insert(QStringLiteral("peak"), peak);
    out.insert(QStringLiteral("rms"), count ? std::sqrt(sum / count) : 0.0);
    return out;
}

void AudioAnalyzer::publish(AudioDsp::Frame f)
{
    if (!m_active)
        return;
    const float up = rateFor(0.75f, m_fps), down = rateFor(0.16f, m_fps);
    for (int i = 0; i < kBands; ++i) {
        const float t = f.bands[i] > m_bands[i] ? up : down;
        m_bands[i] += (f.bands[i] - m_bands[i]) * t;
    }
    m_wave = std::move(f.wave);
    auto ease = [&](double &cur, double target) { cur += (target - cur) * (target > cur ? up : down); };
    ease(m_bass, f.bass);
    ease(m_mid, f.mid);
    ease(m_treble, f.treble);
    ease(m_level, f.level);

    const double dt = 1.0 / m_fps;
    m_vuScale.follow(std::max(f.left, f.right), dt);
    m_needleLeft.step(m_vuScale.place(f.left), dt);
    m_needleRight.step(m_vuScale.place(f.right), dt);
    m_needle.step(m_vuScale.place(std::sqrt((f.left * f.left + f.right * f.right) / 2)), dt);

    m_beat *= std::pow(0.86, 60.0 / m_fps);
    double strength = 0;
    if (m_beats.feed(f.bassEnergy, &strength)) {
        m_beat = std::max(m_beat, strength);
        emit beatDetected(strength);
    }
    emit frame();
}

void AudioAnalyzer::simulateStep()
{
    // Pretend signal to preview skins without music: 120 BPM, kick + hi-hat.
    m_simT += 1.0 / m_fps;
    const double sens = m_sensitivity;
    const double beatPhase = std::fmod(m_simT * 2.0, 1.0);
    const double kick = std::exp(-beatPhase * 9.0);
    const double hat = std::exp(-std::fmod(m_simT * 2.0 + 0.5, 1.0) * 14.0);

    AudioDsp::Frame r;
    r.bands.resize(kBands);
    for (int i = 0; i < kBands; ++i) {
        const double x = double(i) / kBands;
        double v = 0.55 - 0.25 * x + 0.12 * std::sin(m_simT * 3.1 + i * 0.45) + 0.08 * std::sin(m_simT * 7.3 - i * 0.9);
        v += kick * std::exp(-x * 9.0) * 0.6;
        v += hat * std::exp(-(1.0 - x) * 5.0) * 0.35;
        r.bands[i] = float(std::clamp(v * sens, 0.0, 1.0));
    }
    r.wave.resize(kWave);
    for (int i = 0; i < kWave; ++i) {
        const double t = m_simT * 40 + i * 0.18;
        r.wave[i] = float(std::clamp((0.5 * std::sin(t) * (0.4 + kick) + 0.2 * std::sin(t * 3.7)) * sens, -1.0, 1.0));
    }
    r.bass = float(0.35 + 0.6 * kick);
    r.mid = float(0.45 + 0.1 * std::sin(m_simT * 2.3));
    r.treble = float(0.25 + 0.4 * hat);
    r.level = float(0.55 + 0.3 * kick);
    r.bassEnergy = float(0.002 + 0.05 * kick * kick);
    // The two sides of a record are never quite the same.
    r.left = float(0.1 * (0.55 + 0.45 * kick) * (1 + 0.16 * std::sin(m_simT * 1.7)));
    r.right = float(0.1 * (0.5 + 0.4 * kick + 0.15 * hat) * (1 + 0.16 * std::sin(m_simT * 1.3 + 1.1)));
    publish(std::move(r));
}

QList<qreal> AudioAnalyzer::energy() const
{
    QList<qreal> out(8, 0.0);
    const int per = int(m_bands.size()) / 8;
    if (per <= 0)
        return out;
    for (int g = 0; g < 8; ++g) {
        double sum = 0, peak = 0;
        for (int i = g * per; i < (g + 1) * per; ++i) {
            sum += m_bands[size_t(i)];
            peak = std::max(peak, double(m_bands[size_t(i)]));
        }
        out[g] = std::min(1.0, 0.6 * sum / per + 0.4 * peak); // average with a bit of the peak: lively but stable
    }
    return out;
}
