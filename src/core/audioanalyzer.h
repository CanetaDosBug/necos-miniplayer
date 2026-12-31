#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <atomic>
#include <complex>
#include <functional>
#include <memory>
#include <thread>
#include <vector>

class AudioCapture;
class QJSEngine;
class QQmlEngine;

// Visualizer math, kept apart from capture so it can be unit-tested.
namespace AudioDsp {
constexpr int kSampleRate = 44100;
constexpr int kFftSize = 2048;
constexpr int kBands = 64;
constexpr int kWave = 128;

struct Frame {
    std::vector<float> bands, wave;
    float bass = 0, mid = 0, treble = 0, level = 0, bassEnergy = 0;
    float left = 0, right = 0; // loudness of each side since the last frame (RMS)
};

void fft(std::vector<std::complex<float>> &a);
float bandFreq(int i); // lower edge of band i (log scale)
// `ring` is a circular buffer of kFftSize samples; `head` points at the oldest sample.
Frame analyze(const std::vector<float> &ring, size_t head, double sensitivity, int sampleRate = kSampleRate);
} // namespace AudioDsp

// Beat detection: bass energy well above the average of the last second.
class BeatDetector
{
public:
    void reset(int fps);
    bool feed(float bassEnergy, double *strength = nullptr);

private:
    std::vector<float> m_hist;
    size_t m_idx = 0;
    size_t m_filled = 0;
    int m_fps = 60;
    int m_sinceBeat = 1000;
};

// The needle of a VU meter. It is slow on purpose: a steady tone takes it to 99 % of its place in
// 0.3 s, it goes a little too far (1 to 1.5 %) and comes back, and it falls just as it rose.
class VuNeedle
{
public:
    double step(double target, double seconds); // moves it, and says where it is (0..1)
    double place() const { return m_place; }

private:
    double m_place = 0;
    double m_speed = 0;
};

// What 0 VU is. Music comes in at any loudness, so the scale follows it: the loud parts of the
// last half minute or so reach 0 VU, and only what is louder than them gets into the red.
class VuScale
{
public:
    // Loudness (RMS) → a place on the needle's scale, which is even in amplitude like a real one:
    // 0.07 = -20 VU, 0.22 = -10, 0.707 = 0 VU, 1 = +3.
    void follow(double loudest, double seconds);
    double place(double loudness) const;

private:
    double m_zero = 0;
};

// Captures what is coming out of the speakers, runs an FFT and publishes frequency bands,
// bass/mid/treble, level and beats. Only runs while `active` is true (the player turns it off
// when hidden or paused). When it stops, the bars glide down to rest instead of freezing.
class AudioAnalyzer : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Audio)
    QML_SINGLETON
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool simulate READ simulate WRITE setSimulate NOTIFY simulateChanged)
    Q_PROPERTY(bool captureAvailable READ captureAvailable NOTIFY captureAvailableChanged)
    Q_PROPERTY(int fps READ fps WRITE setFps NOTIFY fpsChanged)
    Q_PROPERTY(double sensitivity READ sensitivity WRITE setSensitivity NOTIFY sensitivityChanged)
    Q_PROPERTY(double bass READ bass NOTIFY frame)
    Q_PROPERTY(double mid READ mid NOTIFY frame)
    Q_PROPERTY(double treble READ treble NOTIFY frame)
    Q_PROPERTY(double level READ level NOTIFY frame)
    Q_PROPERTY(double beat READ beat NOTIFY frame)
    // VU meters: where the needle is, from rest (0) to +3 VU (1). 0 VU is at 0.707.
    Q_PROPERTY(double vu READ vu NOTIFY frame)
    Q_PROPERTY(double vuLeft READ vuLeft NOTIFY frame)
    Q_PROPERTY(double vuRight READ vuRight NOTIFY frame)
    // The spectrum folded into 8 bands, deep bass first (for shapes that morph with the music).
    Q_PROPERTY(QList<qreal> energy READ energy NOTIFY frame)

public:
    static constexpr int kBands = AudioDsp::kBands;
    static constexpr int kWave = AudioDsp::kWave;

    // No default argument on purpose: a default-constructible singleton would make QML create a
    // second instance instead of calling create() and using the app's one.
    explicit AudioAnalyzer(QObject *parent);
    ~AudioAnalyzer() override;
    static AudioAnalyzer *instance() { return s_instance; }
    static AudioAnalyzer *create(QQmlEngine *, QJSEngine *);

    bool active() const { return m_active; }
    void setActive(bool on);
    bool simulate() const { return m_simulate; }
    void setSimulate(bool on);
    bool captureAvailable() const { return m_captureAvailable; }
    int fps() const { return m_fps; }
    void setFps(int fps);
    double sensitivity() const { return m_sensitivity; }
    void setSensitivity(double s);

    double bass() const { return m_bass; }
    double mid() const { return m_mid; }
    double treble() const { return m_treble; }
    double level() const { return m_level; }
    double beat() const { return m_beat; }
    double vu() const { return m_needle.place(); }
    double vuLeft() const { return m_needleLeft.place(); }
    double vuRight() const { return m_needleRight.place(); }

    const std::vector<float> &bands() const { return m_bands; }
    QList<qreal> energy() const;
    const std::vector<float> &wave() const { return m_wave; }

    // Diagnostics: opens the capture for `ms` milliseconds and returns {ok, error, peak, rms, source}.
    static QVariantMap probe(int ms);

    // Tests: a stand-in for the platform's capture (set it before creating the analyzer), and how
    // long to wait before trying to open the capture again after it failed.
    using CaptureFactory = std::function<std::unique_ptr<AudioCapture>()>;
    static void setCaptureFactory(CaptureFactory factory);
    void setRetryInterval(int ms) { m_retryMs = ms; }

signals:
    void activeChanged();
    void simulateChanged();
    void captureAvailableChanged();
    void fpsChanged();
    void sensitivityChanged();
    void frame();
    void beatDetected(double strength);

private:
    void updateRunning();
    void startCapture();
    void stopCapture();
    struct Capture;
    static void captureLoop(std::shared_ptr<Capture> run, int fps, int retryMs, CaptureFactory factory);
    void setCaptureAvailable(bool ok);
    void publish(AudioDsp::Frame f);
    void simulateStep();
    void decayStep();

    static AudioAnalyzer *s_instance;

    bool m_active = false;
    bool m_simulate = false;
    bool m_captureAvailable = true;
    bool m_canCapture = true; // the platform has a capture at all
    int m_retryMs = 10000;
    int m_fps = 60;
    double m_sensitivity = 1.0;

    std::shared_ptr<Capture> m_capture;
    std::vector<std::shared_ptr<Capture>> m_stopped; // told to stop; done or not yet
    QTimer m_startAgain;
    QTimer m_simTimer;
    QTimer m_decayTimer;
    double m_simT = 0;

    std::vector<float> m_bands = std::vector<float>(kBands, 0.f);
    std::vector<float> m_wave = std::vector<float>(kWave, 0.f);
    double m_bass = 0, m_mid = 0, m_treble = 0, m_level = 0, m_beat = 0;
    BeatDetector m_beats;
    VuScale m_vuScale;
    VuNeedle m_needle, m_needleLeft, m_needleRight;
};
