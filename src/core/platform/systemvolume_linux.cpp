// Linux: PipeWire (wpctl) or PulseAudio (pactl), run asynchronously so the UI never waits.
#include "systemvolume.h"

#include <QPointer>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

struct SystemVolume::Private {
    QString tool; // "wpctl" or "pactl"
    QPointer<QProcess> query;
    QPointer<QProcess> setter;
    double pending = -1;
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
        const QString out = QString::fromUtf8(p->readAllStandardOutput());
        if (d->tool == QLatin1String("wpctl")) {
            // "Volume: 0.45" or "Volume: 0.45 [MUTED]"
            const auto m = QRegularExpression(QStringLiteral("Volume:\\s*([0-9.]+)")).match(out);
            if (m.hasMatch() && !d->setter && d->pending < 0)
                publish(m.captured(1).toDouble(), out.contains(QLatin1String("MUTED")));
        } else {
            const auto m = QRegularExpression(QStringLiteral("(\\d+)%")).match(out);
            if (m.hasMatch() && !d->setter && d->pending < 0)
                publish(m.captured(1).toDouble() / 100.0, m_muted);
        }
    });
    connect(p, &QProcess::errorOccurred, p, &QObject::deleteLater);
    if (d->tool == QLatin1String("wpctl"))
        p->start(d->tool, {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")});
    else
        p->start(d->tool, {QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")});
}

void SystemVolume::setVolume(double v)
{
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
        connect(p, &QProcess::finished, this, [p, self] {
            p->deleteLater();
            self(self);
        });
        connect(p, &QProcess::errorOccurred, p, &QObject::deleteLater);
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
