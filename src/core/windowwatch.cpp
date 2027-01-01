#include "windowwatch.h"

#include <QEvent>

void WindowWatch::setWindow(QQuickWindow *window)
{
    if (window == m_window)
        return;
    if (m_window) {
        m_window->removeEventFilter(this);
        disconnect(m_window, &QObject::destroyed, this, nullptr);
    }
    m_window = window;
    if (window) {
        window->installEventFilter(this);
        connect(window, &QObject::destroyed, this, [this] {
            // QPointer has cleared itself, but the bindings still need to hear about it.
            emit windowChanged();
            update();
        });
    }
    emit windowChanged();
    update();
}

bool WindowWatch::eventFilter(QObject *o, QEvent *e)
{
    // (by the time the window hears about it, isExposed() is up to date)
    if (e->type() == QEvent::Expose || e->type() == QEvent::Hide || e->type() == QEvent::DevicePixelRatioChange)
        update();
    return QObject::eventFilter(o, e);
}

void WindowWatch::update()
{
    if (const qreal ratio = m_window ? m_window->effectiveDevicePixelRatio() : 1; ratio != m_ratio) {
        m_ratio = ratio;
        emit ratioChanged();
    }
    const bool exposed = m_window && m_window->isExposed();
    if (exposed == m_exposed)
        return;
    m_exposed = exposed;
    emit exposedChanged();
}
