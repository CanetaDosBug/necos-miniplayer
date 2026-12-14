#include "dragghost.h"

#include <QGuiApplication>
#include <QPaintEvent>
#include <QPainter>
#include <QScreen>

#ifdef HAVE_LAYERSHELL
#include <LayerShellQt/Window>
#endif

DragGhost::DragGhost(QScreen *screen, const QImage &image)
    : m_screen(screen)
    , m_image(image)
{
    QSurfaceFormat fmt = format();
    fmt.setAlphaBufferSize(8);
    setFormat(fmt);
    setFlags(Qt::FramelessWindowHint | Qt::Tool | Qt::WindowStaysOnTopHint | Qt::WindowTransparentForInput
             | Qt::WindowDoesNotAcceptFocus | Qt::NoDropShadowWindowHint);
    setScreen(screen);
    setGeometry(screen->geometry());
    const qreal dpr = image.devicePixelRatio() > 0 ? image.devicePixelRatio() : 1.0;
    m_logicalSize = QSize(qRound(image.width() / dpr), qRound(image.height() / dpr));

#ifdef HAVE_LAYERSHELL
    if (QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        if (auto *ls = LayerShellQt::Window::get(this)) {
            ls->setLayer(LayerShellQt::Window::LayerOverlay);
            ls->setAnchors(LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop | LayerShellQt::Window::AnchorBottom
                                                         | LayerShellQt::Window::AnchorLeft | LayerShellQt::Window::AnchorRight));
            ls->setExclusiveZone(-1);
            ls->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
            ls->setActivateOnShow(false);
            ls->setScope(QStringLiteral("necos-miniplayer-drag"));
            ls->setScreen(screen);
        }
    }
#endif
}

void DragGhost::setGlobalPos(const QPoint &topLeft)
{
    if (!m_screen)
        return;
    const QRect before(m_local, m_logicalSize);
    m_local = topLeft - m_screen->geometry().topLeft();
    const QRect after(m_local, m_logicalSize);
    update(QRegion(before.adjusted(-2, -2, 2, 2)) + after.adjusted(-2, -2, 2, 2));
}

void DragGhost::paintEvent(QPaintEvent *event)
{
    QPainter p(this);
    p.setCompositionMode(QPainter::CompositionMode_Source);
    for (const QRect &r : event->region())
        p.fillRect(r, Qt::transparent);
    const QRect target(m_local, m_logicalSize);
    if (!target.intersects(QRect(QPoint(), size())))
        return;
    p.setCompositionMode(QPainter::CompositionMode_SourceOver);
    p.setRenderHint(QPainter::SmoothPixmapTransform);
    p.drawImage(target, m_image);
    if (m_onFirstFrame) {
        auto fn = std::move(m_onFirstFrame);
        m_onFirstFrame = nullptr;
        fn();
    }
}
