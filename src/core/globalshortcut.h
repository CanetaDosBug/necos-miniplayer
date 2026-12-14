#pragma once

#include <QKeySequence>
#include <QObject>

class QAction;

// A system-wide keyboard shortcut (works even when the app has no focus).
// KDE Plasma: KGlobalAccel (also editable in System Settings › Shortcuts).
// Windows: RegisterHotKey. Elsewhere: unsupported (isSupported() == false).
class GlobalShortcut : public QObject
{
    Q_OBJECT

public:
    GlobalShortcut(const QString &id, const QString &description, const QKeySequence &defaultSequence, QObject *parent);
    ~GlobalShortcut() override;

    bool isSupported() const;
    QKeySequence sequence() const { return m_sequence; }
    bool setSequence(const QKeySequence &sequence); // false = could not register (taken / unsupported)

signals:
    void activated();

private:
    bool registerNative(const QKeySequence &sequence);
    void unregisterNative();

    QString m_id;
    QKeySequence m_sequence;
    QAction *m_action = nullptr;
    int m_nativeId = 0;
    class NativeFilter;
    NativeFilter *m_filter = nullptr;
};
