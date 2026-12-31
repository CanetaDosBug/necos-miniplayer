// Linux: PipeWire (wpctl) or PulseAudio (pactl), run asynchronously so the UI never waits.
#include "systemvolume.h"

#include <QPointer>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTimer>
#include <csignal>
#include <sys/prctl.h>
#include <utility>

struct SystemVolume::Private {
    QString tool; // "wpctl" or "pactl"
    QPointer<QProcess> query;
    QPointer<QProcess> setter;
    double pending = -1;
    double delta = 0;
    QPointer<QProcess> ear; // "pactl subscribe": sleeps until something changes
    QTimer calm;            // a slider being dragged says a lot: one answer once it stops
};

SystemVolume::SystemVolume(QObject *parent)
    : QObject(parent)
    , d(new Private)
{
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty())
        d->tool = QStringLiteral("wpctl");
    else if (!QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty())
        d->tool = QStringLiteral("pactl");
    d->calm.setSingleShot(true);
    d->calm.setInterval(120);
    connect(&d->calm, &QTimer::timeout, this, &SystemVolume::stirred);
}

SystemVolume::~SystemVolume()
{
    if (d->ear) {
        d->ear->disconnect(this);
        d->ear->kill();
        d->ear->waitForFinished(500);
    }
    delete d;
}

bool SystemVolume::listening() const { return d->ear != nullptr; }

// PipeWire speaks PulseAudio's language too, so pactl knows about both.
void SystemVolume::listen(bool on)
{
    if (on == listening())
        return;
    if (!on) {
        QProcess *p = std::exchange(d->ear, nullptr);
        p->disconnect(this);
        connect(p, &QProcess::finished, p, &QObject::deleteLater);
        p->kill();
        d->calm.stop();
        emit listeningChanged();
        return;
    }
    const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
    if (pactl.isEmpty())
        return;
    auto *p = new QProcess(this);
    d->ear = p;
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("LC_ALL"), QStringLiteral("C")); // it translates what it says
    p->setProcessEnvironment(env);
    p->setChildProcessModifier([] { ::prctl(PR_SET_PDEATHSIG, SIGTERM); }); // never outlives the app
    connect(p, &QProcess::readyReadStandardOutput, this, [this, p] {
        while (p->canReadLine()) { // "Event 'change' on sink #55": an output, an app's sound, or another output picked
            const QByteArray line = p->readLine();
            if (line.contains(" on sink") || line.contains(" on server"))
                d->calm.start();
        }
    });
    const auto gone = [this, p] { // no sound server, or it went away
        p->deleteLater();
        if (d->ear != p)
            return;
        d->ear = nullptr;
        emit listeningChanged();
    };
    connect(p, &QProcess::finished, this, gone);
    connect(p, &QProcess::errorOccurred, this, [gone](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            gone();
    });
    p->start(pactl, {QStringLiteral("subscribe")});
    emit listeningChanged();
}

bool SystemVolume::available() const { return !d->tool.isEmpty(); }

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
    if (d->tool.isEmpty() || d->query || d->setter || d->pending >= 0)
        return;
    auto *p = new QProcess(this);
    d->query = p;
    connect(p, &QProcess::finished, this, [this, p] {
        p->deleteLater();
        if (p != d->query)
            return;
        d->query = nullptr;
        const double delta = std::exchange(d->delta, 0.0);
        if (p->exitCode() != 0)
            return;
        const QString out = QString::fromUtf8(p->readAllStandardOutput());
        const bool pipewire = d->tool == QLatin1String("wpctl");
        const auto m = QRegularExpression(pipewire ? QStringLiteral("Volume:\\s*([0-9.]+)") : QStringLiteral("(\\d+)%")).match(out);
        bool ok;
        const double level = m.captured(1).toDouble(&ok) / (pipewire ? 1.0 : 100.0);
        if (!ok)
            return;
        publish(level, pipewire ? out.contains(QLatin1String("MUTED")) : m_muted);
        if (delta)
            setVolume(m_volume + delta);
    });
    connect(p, &QProcess::errorOccurred, this, [this, p] {
        if (d->query == p) {
            d->query = nullptr;
            d->delta = 0;
        }
        p->deleteLater();
    });
    if (d->tool == QLatin1String("wpctl"))
        p->start(d->tool, {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")});
    else
        p->start(d->tool, {QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")});
}

void SystemVolume::changeVolume(double delta)
{
    if (d->setter)
        setVolume(m_volume + delta);
    else if (available()) {
        d->delta += delta; // the wheel can turn again before the first answer
        refresh();
    }
}

void SystemVolume::setVolume(double v)
{
    d->query = nullptr;
    d->delta = 0;
    v = qBound(0.0, v, 1.0);
    publish(v, m_muted); // answer the UI immediately; the command runs in the background
    if (d->tool.isEmpty())
        return;
    d->pending = v;
    if (d->setter)
        return; // the running command will pick up the newest value when it finishes
    auto runNext = [this](auto &&self) -> void {
        if (d->pending < 0)
            return;
        const double target = d->pending;
        d->pending = -1;
        auto *p = new QProcess(this);
        d->setter = p;
        connect(p, &QProcess::finished, this, [this, p, self] {
            p->deleteLater();
            d->setter = nullptr;
            self(self);
        });
        connect(p, &QProcess::errorOccurred, this, [this, p](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart) {
                d->setter = nullptr;
                d->pending = -1;
                p->deleteLater();
            }
        });
        if (d->tool == QLatin1String("wpctl"))
            p->start(d->tool, {QStringLiteral("set-volume"), QStringLiteral("-l"), QStringLiteral("1.0"),
                               QStringLiteral("@DEFAULT_AUDIO_SINK@"), QString::number(target, 'f', 3)});
        else
            p->start(d->tool, {QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"),
                               QString::number(qRound(target * 100)) + QLatin1Char('%')});
    };
    runNext(runNext);
}

void SystemVolume::toggleMute()
{
    if (d->tool.isEmpty())
        return;
    publish(m_volume, !m_muted);
    if (d->tool == QLatin1String("wpctl"))
        QProcess::startDetached(d->tool, {QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), QStringLiteral("toggle")});
    else
        QProcess::startDetached(d->tool, {QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"), QStringLiteral("toggle")});
}
