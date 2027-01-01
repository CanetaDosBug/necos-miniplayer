#include "audioanalyzer.h"
#include "audiocapture.h"
#include "visualizeritem.h"

#include <QSignalSpy>
#include <QStandardPaths>
#include <QtTest>
#include <cmath>

// A stand-in for the sound server: refuses to open while `failing`, then plays a 60 Hz tone.
struct FakeCapture : AudioCapture
{
    static inline std::atomic<bool> failing{true};
    static inline std::atomic<int> opens{0};
    bool open(QString *error) override
    {
        ++opens;
        if (failing && error)
            *error = QStringLiteral("no sound server (fake)");
        return !failing;
    }
    int sampleRate() const override { return AudioDsp::kSampleRate; }
    bool read(std::vector<float> &out, int frames, const std::atomic<bool> &stop) override
    {
        // As fast as real sound comes, also where a short sleep is a long one (15 ms on Windows).
        const auto now = std::chrono::steady_clock::now();
        m_due = std::max(m_due, now - std::chrono::milliseconds(200)) + std::chrono::microseconds(1000000LL * frames / sampleRate());
        while (std::chrono::steady_clock::now() < m_due && !stop)
            std::this_thread::sleep_for(std::chrono::milliseconds(2));
        out.resize(size_t(frames));
        for (int i = 0; i < frames; ++i)
            out[size_t(i)] = float(0.6 * std::sin(2 * M_PI * 60 * (m_t++) / sampleRate()));
        return !stop;
    }
    QString sourceName() const override { return QStringLiteral("fake"); }
    static inline std::atomic<bool> stereo{false}; // the left side twice as loud as the right one
    bool sides(float *left, float *right) const override
    {
        *left = 0.4f, *right = 0.2f;
        return stereo;
    }
    long m_t = 0;
    std::chrono::steady_clock::time_point m_due = std::chrono::steady_clock::now();
};

class TstAudio : public QObject
{
    Q_OBJECT

    static std::vector<float> sine(double freq, double amp, double phase0 = 0)
    {
        std::vector<float> ring(AudioDsp::kFftSize);
        for (int i = 0; i < AudioDsp::kFftSize; ++i)
            ring[i] = float(amp * std::sin(2 * M_PI * freq * i / AudioDsp::kSampleRate + phase0));
        return ring;
    }
    static int bandOf(double freq)
    {
        for (int i = 0; i < AudioDsp::kBands; ++i)
            if (freq >= AudioDsp::bandFreq(i) && freq < AudioDsp::bandFreq(i + 1))
                return i;
        return -1;
    }

private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test"));
    }

    void bandsAreLogarithmic()
    {
        QVERIFY(qAbs(AudioDsp::bandFreq(0) - 40.f) < 0.01f);
        QVERIFY(qAbs(AudioDsp::bandFreq(AudioDsp::kBands) - 16000.f) < 1.f);
        for (int i = 0; i < AudioDsp::kBands; ++i)
            QVERIFY(AudioDsp::bandFreq(i + 1) > AudioDsp::bandFreq(i));
    }

    void sinePeaksAtItsBand_data()
    {
        QTest::addColumn<double>("freq");
        for (double f : {80.0, 250.0, 1000.0, 3000.0, 8000.0})
            QTest::newRow(qPrintable(QString::number(f) + " Hz")) << f;
    }
    void sinePeaksAtItsBand()
    {
        QFETCH(double, freq);
        const auto f = AudioDsp::analyze(sine(freq, 0.5), 0, 1.0);
        const int expected = bandOf(freq);
        const int peak = int(std::max_element(f.bands.begin(), f.bands.end()) - f.bands.begin());
        QVERIFY2(std::abs(peak - expected) <= 1, qPrintable(QString("peak in band %1, expected %2").arg(peak).arg(expected)));
        // Far from the frequency, almost nothing.
        const int far = expected > AudioDsp::kBands / 2 ? 2 : AudioDsp::kBands - 3;
        QVERIFY(f.bands[far] < f.bands[peak] - 0.3f);
    }

    void bandsBelowFirstBinStayFinite()
    {
        // At high device rates the first bin is above 40 Hz. A tone in bin 3
        // makes bin 2 louder than bin 1, so extrapolating backwards goes negative.
        const auto tone = sine(3.0 * AudioDsp::kSampleRate / AudioDsp::kFftSize, 0.5);
        for (int rate : {96000, 192000}) {
            const auto f = AudioDsp::analyze(tone, 0, 1.0, rate);
            for (float band : f.bands)
                QVERIFY(std::isfinite(band));
            QVERIFY(std::isfinite(f.bass));
        }
    }

    void bassVersusTreble()
    {
        const auto low = AudioDsp::analyze(sine(60, 0.6), 0, 1.0);
        QVERIFY(low.bass > low.treble + 0.3f);
        QVERIFY(low.bassEnergy > 0.01f);
        const auto high = AudioDsp::analyze(sine(6000, 0.6), 0, 1.0);
        QVERIFY(high.treble > high.bass + 0.3f);
        QVERIFY(high.bassEnergy < low.bassEnergy / 100);
    }

    // A VU needle is 99 % of the way in 0.3 s, goes 1 to 1.5 % too far, and falls as it rose.
    void vuNeedleMovesLikeOne()
    {
        for (int fps : {30, 60, 120}) {
            const double dt = 1.0 / fps;
            VuNeedle n;
            double there = 0, top = 0;
            for (double t = dt; t < 2; t += dt) {
                top = std::max(top, n.step(0.7, dt));
                if (there == 0 && n.place() >= 0.99 * 0.7)
                    there = t;
            }
            QVERIFY2(there > 0.26 && there < 0.35, qPrintable(QString("%1 s at %2 fps").arg(there).arg(fps)));
            QVERIFY2(top > 1.009 * 0.7 && top < 1.016 * 0.7, qPrintable(QString::number(top / 0.7)));
            QVERIFY(qAbs(n.place() - 0.7) < 0.001);
            double down = 0;
            for (double t = dt; down == 0; t += dt)
                if (n.step(0, dt) <= 0.01 * 0.7)
                    down = t;
            QVERIFY2(down > 0.26 && down < 0.35, qPrintable(QString("%1 s down").arg(down)));
            for (int i = 0; i < fps; ++i)
                QVERIFY(n.step(9, dt) <= 1.0); // the pin at the end
        }
    }

    // The scale is a real one (even in amplitude) and finds 0 VU in the music itself.
    void vuScaleFindsZero()
    {
        for (double loud : {0.3, 0.01}) { // (a loud system and a quiet one)
            VuScale s;
            for (int i = 0; i < 60 * 60; ++i)
                s.follow(loud, 1 / 60.0);
            QVERIFY(qAbs(s.place(loud) - 0.707) < 0.02);
            QVERIFY(qAbs(s.place(loud * 0.3162) - 0.2236) < 0.01); // -10 VU
            QVERIFY(qAbs(s.place(loud * 0.1) - 0.0707) < 0.01);    // -20 VU
            QCOMPARE(s.place(loud * 2), 1.0);                      // +6: past the end of the scale
            for (int i = 0; i < 6000; ++i)
                s.follow(0, 1 / 60.0); // silence says nothing about how loud the music is
            QVERIFY(qAbs(s.place(loud) - 0.707) < 0.02);
            for (int i = 0; i < 60 * 60; ++i)
                s.follow(loud / 2, 1 / 60.0); // a quieter song: a minute later it fills the scale too
            QVERIFY(s.place(loud / 2) > 0.65);
        }
        VuScale nothing;
        nothing.follow(0.0004, 1); // the noise of a sound card isn't music
        QVERIFY(nothing.place(0.0004) < 0.08);
    }

    void vuHasTwoSides()
    {
        FakeCapture::failing = false;
        AudioAnalyzer::setCaptureFactory([] { return std::make_unique<FakeCapture>(); });
        AudioAnalyzer a(nullptr);
        a.setActive(true);
        QTRY_VERIFY_WITH_TIMEOUT(a.vu() > 0.5, 10000);
        QVERIFY(qAbs(a.vuLeft() - a.vuRight()) < 1e-6); // one channel: both needles together
        FakeCapture::stereo = true;
        QTRY_VERIFY_WITH_TIMEOUT(a.vuLeft() > 1.9 * a.vuRight() && a.vuLeft() > 0.5, 10000);
        QVERIFY(a.vu() < a.vuLeft() && a.vu() > a.vuRight());
        a.setActive(false);
        QTRY_COMPARE_WITH_TIMEOUT(a.vuLeft(), 0.0, 10000);
        QCOMPARE(a.vuRight(), 0.0);
        FakeCapture::stereo = false;
        FakeCapture::failing = true;
        AudioAnalyzer::setCaptureFactory({});
    }

    void silenceIsZero()
    {
        const auto f = AudioDsp::analyze(std::vector<float>(AudioDsp::kFftSize, 0.f), 0, 1.0);
        for (float b : f.bands)
            QCOMPARE(b, 0.f);
        QCOMPARE(f.level, 0.f);
        QCOMPARE(int(f.wave.size()), AudioDsp::kWave);
    }

    void sensitivityRaisesLevels()
    {
        const auto ring = sine(1000, 0.05);
        QVERIFY(AudioDsp::analyze(ring, 0, 3.0).level > AudioDsp::analyze(ring, 0, 1.0).level);
    }

    void beatDetectorFindsKicks()
    {
        BeatDetector b;
        b.reset(60);
        int beats = 0;
        for (int frame = 0; frame < 60 * 4; ++frame) { // 4 s a 120 BPM = 8 batidas
            const bool kick = frame % 30 < 2;
            double strength = 0;
            if (b.feed(kick ? 0.05f : 0.002f, &strength)) {
                ++beats;
                QVERIFY(strength >= 0.4 && strength <= 1.0);
            }
        }
        QVERIFY2(beats >= 6 && beats <= 8, qPrintable(QString::number(beats)));

        BeatDetector flat;
        flat.reset(60);
        int none = 0;
        for (int i = 0; i < 240; ++i)
            none += flat.feed(0.02f);
        QCOMPARE(none, 0);
    }

    void simulationProducesFramesAndBeats()
    {
        AudioAnalyzer a(nullptr);
        QSignalSpy frames(&a, &AudioAnalyzer::frame);
        QSignalSpy beats(&a, &AudioAnalyzer::beatDetected);
        a.setSimulate(true);
        a.setActive(true);
        QTRY_VERIFY_WITH_TIMEOUT(beats.count() >= 2, 15000);
        QVERIFY(frames.count() > 30);
        QVERIFY(a.bass() > 0.1);
        // Turned off, everything glides back to rest (no frozen spectrum left on screen).
        a.setActive(false);
        QTRY_COMPARE_WITH_TIMEOUT(a.bass(), 0.0, 10000);
        QTRY_COMPARE_WITH_TIMEOUT(a.bands()[10], 0.f, 10000);
        QTest::qWait(120); // the frame that announces "at rest"
        const int settled = frames.count();
        QTest::qWait(300);
        QCOMPARE(frames.count(), settled); // and then it stops costing anything
    }

    void settingsClamp()
    {
        AudioAnalyzer a(nullptr);
        a.setFps(500);
        QCOMPARE(a.fps(), 120);
        a.setFps(1);
        QCOMPARE(a.fps(), 15);
        a.setSensitivity(100);
        QCOMPARE(a.sensitivity(), 4.0);
        a.setFps(60);
        a.setSensitivity(1.0);
    }

    void resampleSymmetric()
    {
        std::vector<float> src(64);
        for (int i = 0; i < 64; ++i)
            src[i] = 1.f - i / 64.f; // strong bass, weak treble
        const auto plain = VisualizerItem::resample(src, 8, 1.0, false);
        QVERIFY(plain.front() > plain.back());
        const auto sym = VisualizerItem::resample(src, 8, 1.0, true);
        QVERIFY(sym[3] > sym[0]);
        QVERIFY(sym[4] > sym[7]);
        QCOMPARE(sym[3], sym[4]);
        const auto loud = VisualizerItem::resample(src, 8, 3.0, false);
        for (float v : loud)
            QVERIFY(v <= 1.f);
    }

    // A capture that can't be opened (sound server restarting, not up yet at login) is tried
    // again: the simulation stands in meanwhile, and the real sound comes back by itself.
    // Turning the analyzer off and on while it fails never freezes the app.
    void captureIsRetriedAfterAFailure()
    {
        AudioAnalyzer::setCaptureFactory([] { return std::make_unique<FakeCapture>(); });
        FakeCapture::failing = true;
        FakeCapture::opens = 0;
        {
            AudioAnalyzer a(nullptr);
            a.setRetryInterval(60);
            QSignalSpy frames(&a, &AudioAnalyzer::frame);
            a.setActive(true);
            QTRY_VERIFY_WITH_TIMEOUT(!a.captureAvailable(), 10000);
            QTRY_VERIFY_WITH_TIMEOUT(frames.count() > 5, 10000); // simulated meanwhile
            QTRY_VERIFY_WITH_TIMEOUT(FakeCapture::opens >= 3, 10000); // and still trying
            // Off and on again while failing, then it works: the stale "failed" reports of the old
            // thread must not stop (or wait for) the new one.
            for (int i = 0; i < 5; ++i) {
                a.setActive(false);
                a.setActive(true);
            }
            FakeCapture::failing = false;
            a.setActive(false);
            a.setActive(true);
            QTRY_VERIFY_WITH_TIMEOUT(a.captureAvailable(), 10000);
            QTRY_VERIFY_WITH_TIMEOUT(a.bass() > 0.1, 10000); // frames from the 60 Hz tone
            QTest::qWait(150);
            QVERIFY(a.captureAvailable());
            a.setActive(false);
        }
        AudioAnalyzer::setCaptureFactory({});
    }

    void busyUiHasOnlyOneFrameWaiting()
    {
        struct Device : FakeCapture {
            std::shared_ptr<QSemaphore> reads;
            bool open(QString *) override { return true; }
            bool read(std::vector<float> &out, int frames, const std::atomic<bool> &stop) override
            {
                reads->release();
                return FakeCapture::read(out, frames, stop);
            }
        };
        auto reads = std::make_shared<QSemaphore>();
        AudioAnalyzer::setCaptureFactory([reads] {
            auto device = std::make_unique<Device>();
            device->reads = reads;
            return device;
        });
        auto reset = qScopeGuard([] { AudioAnalyzer::setCaptureFactory({}); });
        AudioAnalyzer a(nullptr);
        QSignalSpy frames(&a, &AudioAnalyzer::frame);
        a.setActive(true);
        QVERIFY(reads->tryAcquire(8, 2000));
        QCoreApplication::sendPostedEvents(&a, QEvent::MetaCall);
        QCOMPARE(frames.size(), 1);
        QTRY_VERIFY(frames.size() > 1);
    }

    void blockedCapturesAreBoundedAndRestart()
    {
        struct Gate {
            QSemaphore entered, resume;
            std::atomic<int> blocked{0};
            std::atomic<bool> open{false};
        };
        struct Device : FakeCapture {
            std::shared_ptr<Gate> gate;
            bool open(QString *) override { return true; }
            bool read(std::vector<float> &out, int frames, const std::atomic<bool> &stop) override
            {
                if (!gate->open) {
                    ++gate->blocked;
                    gate->entered.release();
                    gate->resume.acquire();
                    --gate->blocked;
                }
                return FakeCapture::read(out, frames, stop);
            }
        };
        auto gate = std::make_shared<Gate>();
        AudioAnalyzer::setCaptureFactory([gate] {
            auto device = std::make_unique<Device>();
            device->gate = gate;
            return device;
        });
        AudioAnalyzer a(nullptr);
        auto reset = qScopeGuard([&] {
            a.setActive(false);
            gate->open = true;
            gate->resume.release(20);
            AudioAnalyzer::setCaptureFactory({});
        });
        a.setRetryInterval(40);
        a.setActive(true);
        QVERIFY(gate->entered.tryAcquire(1, 10000));
        for (int i = 0; i < 10; ++i) {
            a.setActive(false);
            a.setActive(true);
            gate->entered.tryAcquire(1, 60);
            QVERIFY(gate->blocked <= 5);
        }
        QTRY_VERIFY_WITH_TIMEOUT(gate->blocked >= 2, 10000);
        gate->open = true; // the sound server answers again
        gate->resume.release(20);
        QTRY_COMPARE_WITH_TIMEOUT(gate->blocked.load(), 0, 10000);
        QTRY_VERIFY_WITH_TIMEOUT(a.bass() > 0.1, 10000);
    }

    void stopDoesNotWaitForTheDevice()
    {
        struct Stalled : FakeCapture {
            std::shared_ptr<QSemaphore> entered, resume, left;
            bool open(QString *) override { return true; }
            bool read(std::vector<float> &, int, const std::atomic<bool> &) override
            {
                entered->release();
                resume->tryAcquire(1, 2000); // even a stop can't interrupt this read
                left->release();
                return true;
            }
        };
        auto entered = std::make_shared<QSemaphore>();
        auto resume = std::make_shared<QSemaphore>();
        auto left = std::make_shared<QSemaphore>();
        AudioAnalyzer::setCaptureFactory([=] {
            auto device = std::make_unique<Stalled>();
            device->entered = entered;
            device->resume = resume;
            device->left = left;
            return device;
        });
        auto reset = qScopeGuard([] { AudioAnalyzer::setCaptureFactory({}); });
        auto a = std::make_unique<AudioAnalyzer>(nullptr);
        a->setActive(true);
        QVERIFY(entered->tryAcquire(1, 1000));
        QElapsedTimer timer;
        timer.start();
        a->setActive(false);
        QVERIFY(timer.elapsed() < 200);
        a->setActive(true);
        QVERIFY(entered->tryAcquire(1, 1000));
        timer.restart();
        a.reset();
        QVERIFY(timer.elapsed() < 200);
        resume->release(2);
        QVERIFY(left->tryAcquire(2, 1000));
    }

    void probeLosesDevice()
    {
        struct Gone : FakeCapture {
            bool open(QString *) override { return true; }
            bool read(std::vector<float> &, int, const std::atomic<bool> &) override { return false; }
        };
        AudioAnalyzer::setCaptureFactory([] { return std::make_unique<Gone>(); });
        const auto reset = qScopeGuard([] { AudioAnalyzer::setCaptureFactory({}); });
        const auto result = AudioAnalyzer::probe(100);
        QVERIFY(!result["ok"].toBool());
        QVERIFY(!result["error"].toString().isEmpty());
    }

    void realCaptureProbe()
    {
        const auto r = AudioAnalyzer::probe(300);
        if (!r["ok"].toBool())
            QSKIP(qPrintable("no audio server: " + r["error"].toString()));
        QVERIFY(r.contains("peak"));
        QVERIFY(r["peak"].toDouble() >= 0);
    }
};

QTEST_GUILESS_MAIN(TstAudio)
#include "tst_audio.moc"
