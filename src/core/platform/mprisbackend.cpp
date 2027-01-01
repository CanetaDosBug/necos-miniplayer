// Linux: MPRIS over D-Bus. Spotify, Firefox/Chrome/Brave (YouTube, YT Music, Spotify Web,
// SoundCloud…), VLC, Rhythmbox, Elisa and every other MPRIS player.
#include "mediabackend.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QElapsedTimer>
#include <QDBusVariant>
#include <QHash>
#include <QStringList>
#include <algorithm>

namespace {
const QString kPrefix = QStringLiteral("org.mpris.MediaPlayer2.");
const QString kPath = QStringLiteral("/org/mpris/MediaPlayer2");
const QString kRootIface = QStringLiteral("org.mpris.MediaPlayer2");
const QString kPlayerIface = QStringLiteral("org.mpris.MediaPlayer2.Player");
const QString kPropsIface = QStringLiteral("org.freedesktop.DBus.Properties");
const QString kPosition = QStringLiteral("Position");

// D-Bus hands nested dictionaries over as QDBusArgument; unwrap them recursively.
QVariant unwrap(const QVariant &v)
{
    if (v.canConvert<QDBusVariant>())
        return unwrap(v.value<QDBusVariant>().variant());
    if (v.userType() == qMetaTypeId<QDBusArgument>()) {
        const auto arg = v.value<QDBusArgument>();
        switch (arg.currentType()) {
        case QDBusArgument::MapType: {
            QVariantMap out;
            const auto m = qdbus_cast<QVariantMap>(arg);
            for (auto it = m.begin(); it != m.end(); ++it)
                out.insert(it.key(), unwrap(it.value()));
            return out;
        }
        case QDBusArgument::ArrayType:
            return qdbus_cast<QStringList>(arg);
        default:
            return v;
        }
    }
    if (v.userType() == qMetaTypeId<QDBusObjectPath>())
        return v.value<QDBusObjectPath>().path();
    return v;
}

class MprisBackend : public MediaBackend
{
    Q_OBJECT
public:
    explicit MprisBackend(QObject *parent)
        : MediaBackend(parent)
    {
        auto bus = QDBusConnection::sessionBus();
        bus.connect(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                    QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameOwnerChanged"),
                    this, SLOT(onNameOwnerChanged(QString, QString, QString)));
        bus.connect(QString(), kPath, kPropsIface, QStringLiteral("PropertiesChanged"), this, SLOT(onPropertiesChanged(QDBusMessage)));
        bus.connect(QString(), kPath, kPlayerIface, QStringLiteral("Seeked"), this, SLOT(onSeeked(QDBusMessage)));
        // Existing players are announced after the constructor returns, so the controller is connected.
        QMetaObject::invokeMethod(this, [this] {
            auto bus = QDBusConnection::sessionBus();
            if (!bus.interface())
                return;
            const auto names = bus.interface()->registeredServiceNames().value();
            for (const auto &name : names) {
                if (name.startsWith(kPrefix))
                    add(name, bus.interface()->serviceOwner(name).value());
            }
        }, Qt::QueuedConnection);
    }

    void playPause(const QString &id) override { call(id, QStringLiteral("PlayPause")); }
    void next(const QString &id) override { call(id, QStringLiteral("Next")); }
    void previous(const QString &id) override { call(id, QStringLiteral("Previous")); }
    void seek(const QString &id, qint64 ms, qint64 currentMs, const QString &trackId) override
    {
        m_updates[id][kPosition] = ++m_order;
        // SetPosition needs a real track id; without one (or with the spec's "NoTrack") seek relatively.
        if (!trackId.isEmpty() && !trackId.endsWith(QLatin1String("/NoTrack")))
            call(id, QStringLiteral("SetPosition"), {QVariant::fromValue(QDBusObjectPath(trackId)), qint64(ms * 1000)});
        else
            call(id, QStringLiteral("Seek"), {qint64((ms - currentMs) * 1000)});
    }
    void setShuffle(const QString &id, bool on) override { setProp(id, QStringLiteral("Shuffle"), on); }
    void setLoop(const QString &id, const QString &mode) override { setProp(id, QStringLiteral("LoopStatus"), mode); }
    void setVolume(const QString &id, double volume) override { setProp(id, QStringLiteral("Volume"), volume); }
    void raise(const QString &id) override
    {
        QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(id, kPath, kRootIface, QStringLiteral("Raise")));
    }
    // Looked up once per bus connection, in the background (add()): asking D-Bus right here would
    // block the UI every time the active player changes.
    qint64 processId(const QString &id) const override { return m_pids.value(m_owners.value(id)); }

    void refreshPosition(const QString &id) override
    {
        auto msg = QDBusMessage::createMethodCall(id, kPath, kPropsIface, QStringLiteral("Get"));
        msg.setArguments({kPlayerIface, kPosition});
        const auto order = ++m_order;
        QElapsedTimer asked;
        asked.start();
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(msg), this);
        // (an answer counts while the name still belongs to whoever had it when asked)
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, id, asked, order, owner = m_owners.value(id)](QDBusPendingCallWatcher *w) {
            w->deleteLater();
            const QDBusMessage reply = w->reply();
            // The player read its position about halfway through the round trip.
            if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()
                && m_owners.contains(id) && m_owners.value(id) == owner && m_updates.value(id).value(kPosition) < order) {
                m_updates[id][kPosition] = order;
                emit positionReported(id, unwrap(reply.arguments().first()).toLongLong() / 1000, asked.elapsed() / 2);
            }
        });
    }

private slots:
    void onNameOwnerChanged(const QString &name, const QString &oldOwner, const QString &newOwner)
    {
        if (!name.startsWith(kPrefix))
            return;
        if (!oldOwner.isEmpty() && m_owners.remove(name)) {
            m_flags.remove(name);
            m_updates.remove(name);
            if (std::find(m_owners.cbegin(), m_owners.cend(), oldOwner) == m_owners.cend())
                m_pids.remove(oldOwner);
            emit playerRemoved(name);
        }
        if (!newOwner.isEmpty())
            add(name, newOwner);
    }

    void onPropertiesChanged(const QDBusMessage &msg)
    {
        const auto args = msg.arguments();
        if (args.size() < 2)
            return;
        const QString iface = args.at(0).toString();
        if (iface != kPlayerIface && iface != kRootIface)
            return;
        const QString service = serviceFor(msg.service());
        if (service.isEmpty())
            return;
        apply(service, unwrap(args.at(1)).toMap(), ++m_order);
        if (args.size() > 2 && !args.at(2).toStringList().isEmpty())
            fetchAll(service);
    }

    void onSeeked(const QDBusMessage &msg)
    {
        const QString service = serviceFor(msg.service());
        if (!service.isEmpty() && !msg.arguments().isEmpty()) {
            m_updates[service][kPosition] = ++m_order;
            emit positionChanged(service, msg.arguments().first().toLongLong() / 1000);
        }
    }

private:
    QString serviceFor(const QString &owner) const
    {
        for (auto it = m_owners.cbegin(); it != m_owners.cend(); ++it) {
            if (it.value() == owner)
                return it.key();
        }
        return {};
    }

    void add(const QString &service, const QString &owner)
    {
        if (owner.isEmpty() || m_owners.value(service) == owner)
            return;
        m_owners.insert(service, owner);
        emit playerAdded(service, service.mid(kPrefix.size()).section(QLatin1Char('.'), 0, 0));
        fetchAll(service);
        fetchPid(service, owner);
    }

    void fetchPid(const QString &service, const QString &owner)
    {
        if (owner.isEmpty())
            return;
        if (m_pids.contains(owner)) {
            emit processIdChanged(service);
            return;
        }
        auto msg = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                  QStringLiteral("org.freedesktop.DBus"), QStringLiteral("GetConnectionUnixProcessID"));
        msg.setArguments({owner});
        auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(msg), this);
        connect(w, &QDBusPendingCallWatcher::finished, this, [this, service, owner](QDBusPendingCallWatcher *w) {
            w->deleteLater();
            const QDBusMessage reply = w->reply();
            if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty() || m_owners.value(service) != owner)
                return;
            m_pids.insert(owner, reply.arguments().first().toLongLong());
            emit processIdChanged(service);
        });
    }

    void fetchAll(const QString &service)
    {
        auto bus = QDBusConnection::sessionBus();
        for (const auto &iface : {kPlayerIface, kRootIface}) {
            auto msg = QDBusMessage::createMethodCall(service, kPath, kPropsIface, QStringLiteral("GetAll"));
            msg.setArguments({iface});
            const auto order = ++m_order;
            auto *w = new QDBusPendingCallWatcher(bus.asyncCall(msg), this);
            connect(w, &QDBusPendingCallWatcher::finished, this, [this, service, order, owner = m_owners.value(service)](QDBusPendingCallWatcher *w) {
                w->deleteLater();
                const QDBusMessage reply = w->reply();
                if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()
                    && m_owners.contains(service) && m_owners.value(service) == owner)
                    apply(service, unwrap(reply.arguments().first()).toMap(), order);
            });
        }
    }

    void apply(const QString &service, const QVariantMap &props, quint64 order)
    {
        PlayerFlags &flags = m_flags[service];
        bool flagsTouched = false;
        for (auto it = props.cbegin(); it != props.cend(); ++it) {
            const QString &k = it.key();
            // A signal may beat GetAll. Keep the other properties from that answer.
            auto &updates = m_updates[service];
            if (updates.value(k) > order)
                continue;
            const QVariant v = unwrap(it.value());
            if (k == QLatin1String("Metadata")) {
                updates[kPosition] = std::max(updates.value(kPosition), order);
                const auto m = v.toMap();
                TrackInfo t;
                t.title = m.value(QStringLiteral("xesam:title")).toString();
                const auto artist = m.value(QStringLiteral("xesam:artist"));
                t.artist = artist.userType() == QMetaType::QStringList ? artist.toStringList().join(QStringLiteral(", ")) : artist.toString();
                t.album = m.value(QStringLiteral("xesam:album")).toString();
                t.artUrl = m.value(QStringLiteral("mpris:artUrl")).toString();
                t.url = m.value(QStringLiteral("xesam:url")).toString();
                // Old Spotify clients send a domain that no longer serves images.
                t.artUrl.replace(QStringLiteral("https://open.spotify.com/image/"), QStringLiteral("https://i.scdn.co/image/"));
                t.trackId = m.value(QStringLiteral("mpris:trackid")).toString();
                t.lengthMs = m.value(QStringLiteral("mpris:length")).toLongLong() / 1000;
                emit trackChanged(service, t);
            } else if (k == QLatin1String("PlaybackStatus")) {
                emit statusChanged(service, v.toString());
            } else if (k == QLatin1String("Position")) {
                emit positionReported(service, v.toLongLong() / 1000, 0);
            } else if (k == QLatin1String("Rate")) {
                flags.rate = v.toDouble() > 0 ? v.toDouble() : 1.0;
                flagsTouched = true;
            } else if (k == QLatin1String("Shuffle")) {
                flags.shuffle = v.toBool();
                flags.canShuffle = true; // players without shuffle (browsers) leave the property out
                flagsTouched = true;
            } else if (k == QLatin1String("LoopStatus")) {
                flags.loop = v.toString();
                flags.canLoop = true;
                flagsTouched = true;
            } else if (k == QLatin1String("Volume")) {
                flags.volume = v.toDouble();
                flagsTouched = true;
            } else if (k == QLatin1String("CanSeek")) {
                flags.canSeek = v.toBool();
                flagsTouched = true;
            } else if (k == QLatin1String("Identity")) {
                emit identityChanged(service, v.toString());
            } else
                continue;
            updates[k] = order;
        }
        if (flagsTouched)
            emit flagsChanged(service, flags);
    }

    void call(const QString &service, const QString &method, const QVariantList &args = {})
    {
        auto msg = QDBusMessage::createMethodCall(service, kPath, kPlayerIface, method);
        msg.setArguments(args);
        QDBusConnection::sessionBus().asyncCall(msg);
    }

    void setProp(const QString &service, const QString &name, const QVariant &value)
    {
        auto msg = QDBusMessage::createMethodCall(service, kPath, kPropsIface, QStringLiteral("Set"));
        msg.setArguments({kPlayerIface, name, QVariant::fromValue(QDBusVariant(value))});
        QDBusConnection::sessionBus().asyncCall(msg);
    }

    QHash<QString, QString> m_owners; // service → unique bus name (":1.42")
    quint64 m_order = 0;
    QHash<QString, QHash<QString, quint64>> m_updates;
    QHash<QString, PlayerFlags> m_flags;
    QHash<QString, qint64> m_pids; // unique bus name → process id
};
} // namespace

MediaBackend *createMediaBackend(QObject *parent)
{
    if (!QDBusConnection::sessionBus().isConnected())
        return nullptr;
    return new MprisBackend(parent);
}

#include "mprisbackend.moc"
