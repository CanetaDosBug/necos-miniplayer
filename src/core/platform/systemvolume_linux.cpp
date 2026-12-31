// Linux: PipeWire (wpctl) or PulseAudio (pactl), run asynchronously so the UI never waits.
#include "systemvolume.h"

#include <QPointer>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <utility>

struct SystemVolume::Private {
    QString tool; // "wpctl" or "pactl"
    QPointer<QProcess> query;
    QPointer<QProcess> setter;
    double pending = -1;
    double delta = 0;
};

SystemVolume::SystemVolume(QObject *parent)
    : QObject(parent)
    , d(new Private)
{
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty())
        d->tool = QStringLiteral("wpctl");
    else if (!QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty())
        d->tool = QStringLiteral("pactl");
}

SystemVolume::~SystemVolume() { delete d; }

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
