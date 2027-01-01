#pragma once

#include <QPointer>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

// Whether any of a window can be seen. On Wayland a minimized window still calls itself visible
// (nobody tells it otherwise), but nothing of it is exposed any more. And how many pixels of the
// screen one of its pixels is: the screen only knows a whole number when it is scaled to 125 %.
class WindowWatch : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(bool exposed READ exposed NOTIFY exposedChanged)
    Q_PROPERTY(qreal ratio READ ratio NOTIFY ratioChanged)

public:
    using QObject::QObject;
    QQuickWindow *window() const { return m_window; }
    void setWindow(QQuickWindow *window);
    bool exposed() const { return m_exposed; }
    qreal ratio() const { return m_ratio; }
    bool eventFilter(QObject *o, QEvent *e) override;

signals:
    void windowChanged();
    void exposedChanged();
    void ratioChanged();

private:
    void update();
    QPointer<QQuickWindow> m_window;
    bool m_exposed = false;
    qreal m_ratio = 1;
};
