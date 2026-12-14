#pragma once

#include <QImage>
#include <QPointer>
#include <QRasterWindow>
#include <functional>

class QScreen;

// A transparent, click-through, full-screen surface on one monitor that draws a snapshot of the
// player while it is being dragged. One per monitor, so the player can travel between screens.
// The real player window stays still during the drag, which is what keeps dragging smooth on
// Wayland (no feedback loop between "where I asked to be" and "where the compositor put me").
class DragGhost : public QRasterWindow
{
public:
    DragGhost(QScreen *screen, const QImage &image);
    void setGlobalPos(const QPoint &topLeft);
    // Called once, after the first frame was painted (the real player can hide from then on).
    void setOnFirstFrame(std::function<void()> fn) { m_onFirstFrame = std::move(fn); }

protected:
    void paintEvent(QPaintEvent *event) override;

private:
    QPointer<QScreen> m_screen;
    QImage m_image;
    QSize m_logicalSize;
    QPoint m_local{-100000, -100000};
    std::function<void()> m_onFirstFrame;
};
