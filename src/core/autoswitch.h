#pragma once

#include <QObject>
#include <QTime>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QQmlEngine;

// "Switch player automatically": a player per music app ("when the music comes from Spotify →
// Neon HUD") and one for the night ("from 22:00 to 07:00 → Midnight"). The rules act when what
// they look at changes (another app starts playing, night falls); a player you pick by hand stays
// until then, and when no rule applies any more the player you picked comes back.
class AutoSwitch : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(AutoSwitch)
    QML_SINGLETON
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY changed)
    // [{app, skin}]: app = Media.sources key ("spotify", "firefox"…), skin = player id.
    Q_PROPERTY(QVariantList rules READ rules NOTIFY changed)
    // {on, from: "22:00", to: "07:00", skin}
    Q_PROPERTY(QVariantMap night READ night NOTIFY changed)

public:
    // No default argument on purpose (see MediaController).
    explicit AutoSwitch(QObject *parent);
    ~AutoSwitch() override;
    static AutoSwitch *instance() { return s_instance; }
    static AutoSwitch *create(QQmlEngine *, QJSEngine *);

    bool enabled() const { return m_enabled; }
    void setEnabled(bool on);
    QVariantList rules() const;
    QVariantMap night() const;
    Q_INVOKABLE void setRule(const QString &app, const QString &skin); // skin "" removes it
    Q_INVOKABLE void setNight(bool on, const QString &from, const QString &to, const QString &skin);

    // An app that goes by another name since version 1.4 ("io" → "amberol") keeps its player.
    static void alsoFor(const QString &former, const QString &app);
    // Is `now` inside from..to (a window may go past midnight)?
    static bool inWindow(const QTime &from, const QTime &to, const QTime &now);
    // The player the rules want for this music app at this time ("" = no rule applies). An app
    // rule is more specific than the night one, so it wins.
    static QString pick(const QVariantList &rules, const QVariantMap &night, const QString &app, const QTime &now);

    // Checks the rules against what is playing and the clock (called by itself; public for tests).
    void evaluate(const QString &app, const QTime &now);
    // For --snapshot and --render: the settings can be shown, but no player is ever switched
    // (and the one in use is not remembered as picked by hand).
    void setPassive();
    // Is the clock being watched? Only when there is a night rule to act on (for tests).
    bool watchesClock() const { return m_clock.isActive(); }

signals:
    void changed();

private:
    void save();
    void apply(const QString &id);
    void updateClock();

    static AutoSwitch *s_instance;
    bool m_enabled = false;
    QVariantList m_rules;
    QVariantMap m_night;
    QString m_manual;  // the player you chose yourself
    QString m_context; // app + night: the rules act when this changes
    bool m_applying = false;
    bool m_passive = false;
    QTimer m_clock;
};
