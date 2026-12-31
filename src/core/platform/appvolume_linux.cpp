// Linux: per-app volume through the app's PipeWire/PulseAudio streams ("sink inputs").
#include "appvolume.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>
#include <utility>

struct AppVolume::Private {
    QString pactl;
    QList<int> streams; // indexes of the matching sink inputs
    QPointer<QProcess> listing;
    double delta = 0;
    double pending = -1;
    QTimer apply; // coalesces slider drags into a few pactl calls
};

AppVolume::AppVolume(QObject *parent)
    : QObject(parent)
    , d(new Private)
{
    d->pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
    d->apply.setSingleShot(true);
    d->apply.setInterval(40);
    connect(&d->apply, &QTimer::timeout, this, [this] {
        if (d->pending < 0 || d->pactl.isEmpty())
            return;
        const QString pct = QString::number(qRound(d->pending * 100)) + QLatin1Char('%');
        for (int idx : std::as_const(d->streams))
            QProcess::startDetached(d->pactl, {QStringLiteral("set-sink-input-volume"), QString::number(idx), pct});
        d->pending = -1;
    });
}

AppVolume::~AppVolume() { delete d; }

void AppVolume::setTarget(const QString &appKey, const QString &name, qint64 pid)
{
    if (appKey == m_key && pid == m_pid && name == m_name)
        return;
    m_key = appKey;
    m_name = name;
    m_pid = pid;
    d->listing = nullptr; // its answer belongs to the old target, even if it comes back
    d->apply.stop();
    d->pending = -1;
    d->delta = 0;
    d->streams.clear();
    publish(false, m_volume, m_muted);
    refresh();
}

void AppVolume::refresh()
{
    if (d->pactl.isEmpty() || m_key.isEmpty() || d->listing)
        return;
    auto *proc = new QProcess(this);
    d->listing = proc;
    QPointer<AppVolume> self(this);
    connect(proc, &QProcess::finished, this, [self, proc] {
        proc->deleteLater();
        if (!self || self->d->listing != proc || self->m_key.isEmpty())
            return;
        const double delta = std::exchange(self->d->delta, 0.0);
        const QJsonArray list = QJsonDocument::fromJson(proc->readAllStandardOutput()).array();
        QList<int> found;
        double sum = 0;
        int channels = 0;
        bool allMuted = true;
        const QString key = self->m_key, name = self->m_name.toLower();
        for (const auto &v : list) {
            const QJsonObject si = v.toObject();
            const QJsonObject props = si.value(QStringLiteral("properties")).toObject();
            const qint64 pid = props.value(QStringLiteral("application.process.id")).toString().toLongLong();
            QString binary = props.value(QStringLiteral("application.process.binary")).toString().toLower();
            if (binary.endsWith(QLatin1String("-bin")))
                binary.chop(4);
            const QString app = props.value(QStringLiteral("application.name")).toString().toLower();
            // Browsers play sound from a helper process, so the name matters more than the pid.
            const bool match = (self->m_pid > 0 && pid == self->m_pid) || (!binary.isEmpty() && (binary.contains(key) || key.contains(binary)))
                               || (!app.isEmpty() && (app.contains(key) || (!name.isEmpty() && app == name)));
            if (!match)
                continue;
            found << si.value(QStringLiteral("index")).toInt();
            const QJsonObject vol = si.value(QStringLiteral("volume")).toObject();
            for (auto it = vol.begin(); it != vol.end(); ++it) {
                sum += it.value().toObject().value(QStringLiteral("value")).toDouble() / 65536.0;
                ++channels;
            }
            allMuted = allMuted && si.value(QStringLiteral("mute")).toBool();
        }
        self->d->streams = found;
        if (found.isEmpty()) {
            self->publish(false, self->m_volume, false);
            if (delta && self && self->d->listing == proc && proc->exitCode() == 0)
                emit self->noStream(delta);
        } else if (self->d->pending < 0) {
            self->publish(true, channels ? sum / channels : 1.0, allMuted);
            if (delta && channels && self && self->d->listing == proc)
                self->setVolume(self->m_volume + delta);
        }
        if (self && self->d->listing == proc)
            self->d->listing = nullptr;
    });
    connect(proc, &QProcess::errorOccurred, this, [this, proc](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            if (d->listing == proc) {
                d->listing = nullptr;
                d->delta = 0;
            }
            proc->deleteLater();
        }
    });
    proc->start(d->pactl, {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sink-inputs")});
}

void AppVolume::changeVolume(double delta)
{
    if (m_key.isEmpty() || d->pactl.isEmpty()) {
        emit noStream(delta);
    } else if (d->pending >= 0) {
        setVolume(d->pending + delta);
    } else {
        d->delta += delta;
        refresh();
    }
}

void AppVolume::setVolume(double v)
{
    v = qBound(0.0, v, 1.0);
    if (!m_available)
        return;
    d->delta = 0;
    d->listing = nullptr;
    d->pending = v;
    if (!d->apply.isActive())
        d->apply.start();
    publish(true, v, m_muted);
}

void AppVolume::toggleMute()
{
    if (!m_available || d->pactl.isEmpty())
        return;
    const bool mute = !m_muted;
    for (int idx : std::as_const(d->streams))
        QProcess::startDetached(d->pactl, {QStringLiteral("set-sink-input-mute"), QString::number(idx), mute ? QStringLiteral("1") : QStringLiteral("0")});
    publish(true, m_volume, mute);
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
