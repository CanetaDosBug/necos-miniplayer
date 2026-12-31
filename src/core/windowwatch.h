#pragma once

#include <QPointer>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

// Whether any of a window can be seen. On Wayland a minimized window still calls itself visible
// (nobody tells it otherwise), but nothing of it is exposed any more.
class WindowWatch : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(bool exposed READ exposed NOTIFY exposedChanged)

public:
    using QObject::QObject;
    QQuickWindow *window() const { return m_window; }
    void setWindow(QQuickWindow *window);
    bool exposed() const { return m_exposed; }
    bool eventFilter(QObject *o, QEvent *e) override;

signals:
    void windowChanged();
    void exposedChanged();

private:
    void update();
    QPointer<QQuickWindow> m_window;
    bool m_exposed = false;
};
