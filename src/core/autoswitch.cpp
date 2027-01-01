#include "autoswitch.h"
#include "mediacontroller.h"
#include "skinmanager.h"

#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>

AutoSwitch *AutoSwitch::s_instance = nullptr;

namespace {
QTime parseTime(const QVariant &v, const QTime &fallback)
{
    const QTime t = QTime::fromString(v.toString(), QStringLiteral("H:mm"));
    return t.isValid() ? t : fallback;
}

QVariantList savedRules()
{
    return QJsonDocument::fromJson(QSettings().value(QStringLiteral("autoswitch/rules")).toByteArray()).array().toVariantList();
}
QByteArray toJson(const QVariantList &rules) { return QJsonDocument(QJsonArray::fromVariantList(rules)).toJson(QJsonDocument::Compact); }

QString playerFor(const QVariantList &rules, const QString &app)
{
    for (const auto &v : rules) {
        const auto m = v.toMap();
        if (m.value(QStringLiteral("app")).toString() == app && !m.value(QStringLiteral("skin")).toString().isEmpty())
            return m.value(QStringLiteral("skin")).toString();
    }
    return {};
}
} // namespace

AutoSwitch *AutoSwitch::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new AutoSwitch(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

AutoSwitch::AutoSwitch(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_enabled = s.value(QStringLiteral("autoswitch/enabled"), false).toBool();
    m_rules = savedRules();
    m_night = QJsonDocument::fromJson(s.value(QStringLiteral("autoswitch/night")).toByteArray()).object().toVariantMap();
    if (!m_night.contains(QStringLiteral("from")))
        m_night = {{QStringLiteral("on"), false}, {QStringLiteral("from"), QStringLiteral("22:00")},
                   {QStringLiteral("to"), QStringLiteral("07:00")}, {QStringLiteral("skin"), QString()}};
    m_manual = s.value(QStringLiteral("autoswitch/manual")).toString();

    auto now = [this] {
        if (auto *media = MediaController::instance())
            evaluate(media->sourceApp(), QTime::currentTime());
    };
    if (auto *skins = SkinManager::instance()) {
        if (m_manual.isEmpty()) {
            const QString saved = s.value(QStringLiteral("skin/active")).toString();
            m_manual = SkinManager::current(saved) == skins->activeSkinId() ? saved : skins->activeSkinId();
        }
        connect(skins, &SkinManager::activeSkinIdChanged, this, [this, skins] {
            if (m_applying || m_passive)
                return;
            m_manual = skins->activeSkinId(); // you picked it: it stays until the next change
            QSettings().setValue(QStringLiteral("autoswitch/manual"), m_manual);
        });
    }
    if (auto *media = MediaController::instance())
        connect(media, &MediaController::activePlayerChanged, this, now);
    // Night falls (or the day comes) without anything else happening: a look at the clock now and then.
    m_clock.setInterval(30 * 1000);
    connect(&m_clock, &QTimer::timeout, this, now);
    updateClock();
}

// The clock only matters for the night rule, and only while switching is on.
void AutoSwitch::updateClock()
{
    const bool needed = !m_passive && m_enabled && m_night.value(QStringLiteral("on")).toBool()
                        && !m_night.value(QStringLiteral("skin")).toString().isEmpty();
    if (needed && !m_clock.isActive())
        m_clock.start();
    else if (!needed)
        m_clock.stop();
}

void AutoSwitch::setPassive()
{
    m_passive = true;
    updateClock();
}

AutoSwitch::~AutoSwitch()
{
    if (s_instance == this)
        s_instance = nullptr;
}

void AutoSwitch::setEnabled(bool on)
{
    if (on == m_enabled)
        return;
    m_enabled = on;
    m_context.clear(); // turning it on applies the rules right away
    save();
    if (auto *media = MediaController::instance())
        evaluate(media->sourceApp(), QTime::currentTime());
}

// Rules made for a built-in player that is gone go on with the one in its place. What is saved
// keeps the old name, for whoever goes back to an older version.
QVariantList AutoSwitch::rules() const
{
    auto result = m_rules;
    for (auto &rule : result) {
        auto r = rule.toMap();
        r[QStringLiteral("skin")] = SkinManager::current(r.value(QStringLiteral("skin")).toString());
        rule = r;
    }
    return result;
}

QVariantMap AutoSwitch::night() const
{
    auto result = m_night;
    result[QStringLiteral("skin")] = SkinManager::current(m_night.value(QStringLiteral("skin")).toString());
    return result;
}

void AutoSwitch::setRule(const QString &app, const QString &skin)
{
    if (app.isEmpty())
        return;
    QVariantList out;
    bool placed = false;
    for (const auto &v : std::as_const(m_rules)) {
        const auto m = v.toMap();
        if (m.value(QStringLiteral("app")).toString() != app) {
            out << m;
        } else if (!skin.isEmpty() && !placed) {
            out << QVariantMap{{QStringLiteral("app"), app}, {QStringLiteral("skin"), skin}};
            placed = true;
        }
    }
    if (!skin.isEmpty() && !placed)
        out << QVariantMap{{QStringLiteral("app"), app}, {QStringLiteral("skin"), skin}};
    m_rules = out;
    m_context.clear();
    save();
    if (auto *media = MediaController::instance())
        evaluate(media->sourceApp(), QTime::currentTime());
}

void AutoSwitch::alsoFor(const QString &former, const QString &app)
{
    QVariantList rules = s_instance ? s_instance->m_rules : savedRules(); // (the apps are found before it is there)
    const QString skin = playerFor(rules, former);
    if (skin.isEmpty() || !playerFor(rules, app).isEmpty())
        return;
    rules << QVariantMap{{QStringLiteral("app"), app}, {QStringLiteral("skin"), skin}};
    QSettings().setValue(QStringLiteral("autoswitch/rules"), toJson(rules));
    if (s_instance) {
        s_instance->m_rules = rules;
        emit s_instance->changed();
    }
}

void AutoSwitch::setNight(bool on, const QString &from, const QString &to, const QString &skin)
{
    const QString previous = m_night.value(QStringLiteral("skin")).toString();
    m_night = {{QStringLiteral("on"), on},
               {QStringLiteral("from"), parseTime(from, QTime(22, 0)).toString(QStringLiteral("HH:mm"))},
               {QStringLiteral("to"), parseTime(to, QTime(7, 0)).toString(QStringLiteral("HH:mm"))},
               {QStringLiteral("skin"), SkinManager::current(previous) == skin ? previous : skin}};
    m_context.clear();
    save();
    if (auto *media = MediaController::instance())
        evaluate(media->sourceApp(), QTime::currentTime());
}

void AutoSwitch::save()
{
    updateClock();
    QSettings s;
    s.setValue(QStringLiteral("autoswitch/enabled"), m_enabled);
    s.setValue(QStringLiteral("autoswitch/rules"), toJson(m_rules));
    s.setValue(QStringLiteral("autoswitch/night"), QJsonDocument(QJsonObject::fromVariantMap(m_night)).toJson(QJsonDocument::Compact));
    emit changed();
}

bool AutoSwitch::inWindow(const QTime &from, const QTime &to, const QTime &now)
{
    if (from == to)
        return false;
    return from < to ? (now >= from && now < to) : (now >= from || now < to);
}

QString AutoSwitch::pick(const QVariantList &rules, const QVariantMap &night, const QString &app, const QTime &now)
{
    if (const QString own = app.isEmpty() ? QString() : playerFor(rules, app); !own.isEmpty())
        return own;
    if (night.value(QStringLiteral("on")).toBool() && !night.value(QStringLiteral("skin")).toString().isEmpty()
        && inWindow(parseTime(night.value(QStringLiteral("from")), QTime(22, 0)), parseTime(night.value(QStringLiteral("to")), QTime(7, 0)), now))
        return night.value(QStringLiteral("skin")).toString();
    return {};
}

void AutoSwitch::evaluate(const QString &app, const QTime &now)
{
    if (!m_enabled || m_passive)
        return;
    // Music stopping isn't a reason to change the look: the player keeps what it has.
    if (app.isEmpty())
        return;
    const bool isNight = m_night.value(QStringLiteral("on")).toBool()
                         && inWindow(parseTime(m_night.value(QStringLiteral("from")), QTime(22, 0)),
                                     parseTime(m_night.value(QStringLiteral("to")), QTime(7, 0)), now);
    const QString context = app + (isNight ? QStringLiteral("|night") : QStringLiteral("|day"));
    if (context == m_context)
        return; // nothing changed: a player picked by hand meanwhile stays
    m_context = context;
    const QString want = pick(m_rules, m_night, app, now);
    apply(want.isEmpty() ? m_manual : want);
}

void AutoSwitch::apply(const QString &id)
{
    auto *skins = SkinManager::instance();
    if (!skins || id.isEmpty())
        return;
    m_applying = true;
    skins->setActiveSkinId(id);
    m_applying = false;
}
