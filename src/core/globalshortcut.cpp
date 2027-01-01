#include "globalshortcut.h"

#include <QAction>
#include <QCoreApplication>
#include <QSettings>

#ifdef HAVE_KGLOBALACCEL
#include <KGlobalAccel>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#endif

#ifdef Q_OS_WIN
#include <QAbstractNativeEventFilter>
#include <windows.h>

class GlobalShortcut::NativeFilter : public QAbstractNativeEventFilter
{
public:
    explicit NativeFilter(GlobalShortcut *owner) : m_owner(owner) {}
    bool nativeEventFilter(const QByteArray &eventType, void *message, qintptr *) override
    {
        if (eventType != "windows_generic_MSG" && eventType != "windows_dispatcher_MSG")
            return false;
        const MSG *msg = static_cast<const MSG *>(message);
        if (msg->message == WM_HOTKEY && int(msg->wParam) == m_owner->m_nativeId) {
            emit m_owner->activated();
            return true;
        }
        return false;
    }

private:
    GlobalShortcut *m_owner;
};

namespace {
// Qt key → Windows virtual key (the keys people actually use for shortcuts).
UINT toVirtualKey(int key)
{
    if (key >= Qt::Key_A && key <= Qt::Key_Z)
        return UINT('A' + (key - Qt::Key_A));
    if (key >= Qt::Key_0 && key <= Qt::Key_9)
        return UINT('0' + (key - Qt::Key_0));
    if (key >= Qt::Key_F1 && key <= Qt::Key_F24)
        return UINT(VK_F1 + (key - Qt::Key_F1));
    switch (key) {
    case Qt::Key_Space: return VK_SPACE;
    case Qt::Key_Left: return VK_LEFT;
    case Qt::Key_Right: return VK_RIGHT;
    case Qt::Key_Up: return VK_UP;
    case Qt::Key_Down: return VK_DOWN;
    case Qt::Key_Home: return VK_HOME;
    case Qt::Key_End: return VK_END;
    case Qt::Key_Insert: return VK_INSERT;
    case Qt::Key_PageUp: return VK_PRIOR;
    case Qt::Key_PageDown: return VK_NEXT;
    case Qt::Key_Pause: return VK_PAUSE;
    default: break;
    }
    // Punctuation: each keyboard layout has it somewhere else.
    const SHORT found = key > Qt::Key_Space && key <= Qt::Key_AsciiTilde ? VkKeyScanW(WCHAR(key)) : SHORT(-1);
    return found == -1 ? 0 : UINT(LOBYTE(found));
}
} // namespace
#else
class GlobalShortcut::NativeFilter {};
#endif

GlobalShortcut::GlobalShortcut(const QString &id, const QString &description, const QKeySequence &defaultSequence, QObject *parent)
    : QObject(parent)
    , m_id(id)
{
    const QKeySequence saved(QSettings().value(QStringLiteral("shortcuts/") + id, defaultSequence.toString()).toString());
#ifdef HAVE_KGLOBALACCEL
    m_action = new QAction(description, this);
    m_action->setObjectName(id);
    m_action->setProperty("componentName", QCoreApplication::applicationName());
    m_action->setProperty("componentDisplayName", QStringLiteral("Neco's Miniplayer"));
    connect(m_action, &QAction::triggered, this, &GlobalShortcut::activated);
    if (isSupported()) {
        KGlobalAccel::self()->setDefaultShortcut(m_action, {defaultSequence});
        // Autoloading: if the user changed it in System Settings, that wins.
        KGlobalAccel::self()->setShortcut(m_action, {saved}, KGlobalAccel::Autoloading);
        const auto current = KGlobalAccel::self()->shortcut(m_action);
        m_sequence = current.isEmpty() ? QKeySequence() : current.first();
    }
#else
    Q_UNUSED(description)
#ifdef Q_OS_WIN
    m_filter = new NativeFilter(this);
    QCoreApplication::instance()->installNativeEventFilter(m_filter);
#endif
    if (registerNative(saved))
        m_sequence = saved;
#endif
}

GlobalShortcut::~GlobalShortcut()
{
    unregisterNative();
#ifdef Q_OS_WIN
    if (m_filter && QCoreApplication::instance())
        QCoreApplication::instance()->removeNativeEventFilter(m_filter);
    delete m_filter;
#endif
}

bool GlobalShortcut::isSupported() const
{
#ifdef HAVE_KGLOBALACCEL
    auto *iface = QDBusConnection::sessionBus().interface();
    return iface && (iface->isServiceRegistered(QStringLiteral("org.kde.kglobalaccel")).value()
                     || iface->activatableServiceNames().value().contains(QStringLiteral("org.kde.kglobalaccel")));
#elif defined(Q_OS_WIN)
    return true;
#else
    return false;
#endif
}

bool GlobalShortcut::setSequence(const QKeySequence &sequence)
{
    if (sequence == m_sequence) {
        if (sequence.isEmpty()) // (the saved ones may only be someone else's right now: they stay off)
            QSettings().setValue(QStringLiteral("shortcuts/") + m_id, QString());
        return true;
    }
#ifdef HAVE_KGLOBALACCEL
    if (!isSupported())
        return false;
    const auto assign = [this](const QKeySequence &keys) {
        KGlobalAccel::self()->setShortcut(m_action, {keys}, KGlobalAccel::NoAutoloading);
        const auto current = KGlobalAccel::self()->shortcut(m_action);
        return current.isEmpty() ? QKeySequence() : current.first();
    };
    const QKeySequence before = m_sequence;
    m_sequence = assign(sequence);
    const bool ok = m_sequence == sequence;
    if (!ok) // another program has those keys: keep the ones that worked
        m_sequence = assign(before);
    QSettings().setValue(QStringLiteral("shortcuts/") + m_id, m_sequence.toString());
    return ok;
#else
    if (sequence.isEmpty())
        unregisterNative();
    else if (!registerNative(sequence))
        return false;
    m_sequence = sequence;
    QSettings().setValue(QStringLiteral("shortcuts/") + m_id, m_sequence.toString());
    return true;
#endif
}

bool GlobalShortcut::registerNative(const QKeySequence &sequence)
{
#ifdef Q_OS_WIN
    if (sequence.isEmpty())
        return false;
    const QKeyCombination combo = sequence[0];
    const UINT vk = toVirtualKey(combo.key());
    if (!vk)
        return false;
    UINT mods = MOD_NOREPEAT;
    if (combo.keyboardModifiers() & Qt::ControlModifier)
        mods |= MOD_CONTROL;
    if (combo.keyboardModifiers() & Qt::AltModifier)
        mods |= MOD_ALT;
    if (combo.keyboardModifiers() & Qt::ShiftModifier)
        mods |= MOD_SHIFT;
    if (combo.keyboardModifiers() & Qt::MetaModifier)
        mods |= MOD_WIN;
    const int id = m_nativeId == 1 ? 2 : 1; // the keys in use stay until the new ones are ours
    if (!RegisterHotKey(nullptr, id, mods, vk))
        return false;
    unregisterNative();
    m_nativeId = id;
    return true;
#else
    Q_UNUSED(sequence)
    return false;
#endif
}

void GlobalShortcut::unregisterNative()
{
#ifdef Q_OS_WIN
    if (m_nativeId)
        UnregisterHotKey(nullptr, m_nativeId);
#endif
    m_nativeId = 0;
}
