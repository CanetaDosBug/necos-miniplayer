#include "audioanalyzer.h"
#include "visualizeritem.h"

#include <QSignalSpy>
#include <QStandardPaths>
#include <QtTest>
#include <cmath>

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

    void bassVersusTreble()
    {
        const auto low = AudioDsp::analyze(sine(60, 0.6), 0, 1.0);
        QVERIFY(low.bass > low.treble + 0.3f);
        QVERIFY(low.bassEnergy > 0.01f);
        const auto high = AudioDsp::analyze(sine(6000, 0.6), 0, 1.0);
        QVERIFY(high.treble > high.bass + 0.3f);
        QVERIFY(high.bassEnergy < low.bassEnergy / 100);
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
        QTRY_VERIFY_WITH_TIMEOUT(beats.count() >= 2, 4000);
        QVERIFY(frames.count() > 30);
        QVERIFY(a.bass() > 0.1);
        // Turned off, everything glides back to rest (no frozen spectrum left on screen).
        a.setActive(false);
        QTRY_COMPARE_WITH_TIMEOUT(a.bass(), 0.0, 3000);
        QTRY_COMPARE_WITH_TIMEOUT(a.bands()[10], 0.f, 3000);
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
