#include "overlaycontroller.h"
#include "appinfo.h"
#include "dragghost.h"
#include "globalshortcut.h"
#include "localization.h"
#include "lyrics.h"
#include "mediacontroller.h"
#include "menustyle.h"
#include "skinmanager.h"
#include "wholefile.h"

#include <QApplication>
#include <QCursor>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QJSEngine>
#include <QLocale>
#include <QClipboard>
#include <QMenu>
#include <QMessageBox>
#include <QQuickWindow>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QSystemTrayIcon>
#include <QUrl>
#include <QWindow>
#include <algorithm>
#include <cmath>
#include <limits>
#include <utility>

#ifdef HAVE_LAYERSHELL
#include <LayerShellQt/Window>
#endif
#ifdef HAVE_KWINDOWSYSTEM
#include <KWindowEffects>
#endif
#ifdef Q_OS_WIN
#include <windows.h>
#include <shellapi.h>
#endif

OverlayController *OverlayController::s_instance = nullptr;

OverlayController *OverlayController::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new OverlayController(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

OverlayController::OverlayController(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_locked = s.value(QStringLiteral("overlay/locked"), false).toBool();
    m_clickThrough = s.value(QStringLiteral("overlay/clickThrough"), false).toBool();
    m_hideWhenIdle = s.value(QStringLiteral("overlay/hideWhenIdle"), false).toBool();
    m_freezeWhenPaused = s.value(QStringLiteral("overlay/freezeWhenPaused"), true).toBool();
    m_chromeMode = s.value(QStringLiteral("overlay/chrome"), QStringLiteral("auto")).toString();
    m_onlyWithMusic = s.value(QStringLiteral("overlay/onlyWithMusic"), true).toBool();
    m_aboveFullscreen = s.value(QStringLiteral("overlay/aboveFullscreen"), false).toBool();
    m_collapsed = s.value(QStringLiteral("overlay/collapsed"), false).toBool();
    m_scale = qBound(0.4, s.value(QStringLiteral("overlay/scale"), 1.0).toDouble(), 3.0);
    m_opacity = qBound(0.15, s.value(QStringLiteral("overlay/opacity"), 1.0).toDouble(), 1.0);
    m_pos = s.value(QStringLiteral("overlay/pos"), QPoint(-1, -1)).toPoint();
    m_screenName = s.value(QStringLiteral("overlay/screen")).toString();

    m_saveTimer.setSingleShot(true);
    m_saveTimer.setInterval(400);
    connect(&m_saveTimer, &QTimer::timeout, this, &OverlayController::savePosition);
    if (auto *app = qGuiApp) {
        auto watch = [this](QScreen *screen) {
            auto resize = [this, screen] {
                emit screensChanged(); // (their names come with their size)
                if (screen == targetScreen())
                    clampToScreen();
            };
            connect(screen, &QScreen::geometryChanged, this, resize);
            connect(screen, &QScreen::logicalDotsPerInchChanged, this, resize);
        };
        for (auto *screen : app->screens())
            watch(screen);
        connect(app, &QGuiApplication::screenAdded, this, [this, watch](QScreen *screen) {
            watch(screen);
            emit screensChanged();
            if (screen == targetScreen())
                applyScreen();
        });
        connect(app, &QGuiApplication::screenRemoved, this, [this] {
            emit screensChanged();
            QTimer::singleShot(0, this, [this] {
                if (!m_window || !targetScreen())
                    return;
                // Qt may already have reassigned the window, with the old margins.
                if (m_window->screen() != targetScreen() || m_screenName != targetScreen()->name())
                    applyScreen();
                else
                    clampToScreen();
            });
        });
    }
    if (auto *lang = Localization::instance())
        connect(lang, &Localization::languageChanged, this, [this] {
            if (m_menu)
                buildMenu();
            updateTrayTooltip();
        });
#ifdef Q_OS_WIN
    // Windows has no "below fullscreen" layer: poll for fullscreen apps (games, videos, slides).
    m_fullscreenPoll.setInterval(1500);
    connect(&m_fullscreenPoll, &QTimer::timeout, this, &OverlayController::pollFullscreen);
    if (!m_aboveFullscreen)
        m_fullscreenPoll.start();
#endif
}

void OverlayController::savePosition()
{
    QSettings s;
    s.setValue(QStringLiteral("overlay/pos"), m_pos);
    s.setValue(QStringLiteral("overlay/screen"), m_screenName);
}

OverlayController::~OverlayController()
{
    if (m_saveTimer.isActive())
        savePosition(); // closed right after it was moved
    clearGhosts();
    delete m_menu;
    if (s_instance == this)
        s_instance = nullptr;
}

QString OverlayController::platform() const { return QGuiApplication::platformName(); }

QStringList OverlayController::screens() const
{
    QStringList out;
    for (const auto *s : QGuiApplication::screens())
        out << s->name();
    return out;
}

QStringList OverlayController::screenLabels() const
{
    QStringList out;
    const auto all = QGuiApplication::screens();
    for (int i = 0; i < all.size(); ++i) {
        const QScreen *s = all[i];
        QString label = s->name().isEmpty() ? tr("Monitor %1").arg(i + 1) : s->name();
        if (!s->model().isEmpty() && s->model() != s->name())
            label += QStringLiteral(" — ") + s->model();
        label += QStringLiteral(" (%1 × %2)").arg(s->geometry().width()).arg(s->geometry().height());
        out << label;
    }
    return out;
}

QScreen *OverlayController::targetScreen() const
{
    for (auto *s : QGuiApplication::screens()) {
        if (s->name() == m_screenName)
            return s;
    }
    return QGuiApplication::primaryScreen();
}

void OverlayController::standOn(const QScreen *screen)
{
    if (m_screenName == screen->name())
        return;
    m_screenName = screen->name();
    emit screenNameChanged();
}

QScreen *OverlayController::screenFor(const QRect &rect) const
{
    if (QScreen *s = QGuiApplication::screenAt(rect.center()))
        return s;
    // Dropped in a gap between monitors: pick the nearest one.
    QScreen *best = QGuiApplication::primaryScreen();
    qint64 bestDist = std::numeric_limits<qint64>::max();
    for (auto *s : QGuiApplication::screens()) {
        const QRect g = s->geometry();
        const int dx = std::max({g.left() - rect.center().x(), 0, rect.center().x() - g.right()});
        const int dy = std::max({g.top() - rect.center().y(), 0, rect.center().y() - g.bottom()});
        const qint64 d = qint64(dx) * dx + qint64(dy) * dy;
        if (d < bestDist) {
            bestDist = d;
            best = s;
        }
    }
    return best;
}

QPoint OverlayController::globalTopLeft() const
{
    if (!m_layerShell && m_window)
        return m_window->position();
    return targetScreen()->geometry().topLeft() + m_pos;
}

bool OverlayController::blurSupported() const
{
#ifdef HAVE_KWINDOWSYSTEM
    return KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
#else
    return false;
#endif
}

void OverlayController::attach(QWindow *window)
{
    m_window = window;
    window->setFlags(Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint | Qt::Tool | Qt::NoDropShadowWindowHint);
    window->setFlag(Qt::WindowTransparentForInput, m_clickThrough);
    window->setScreen(targetScreen());

#ifdef HAVE_LAYERSHELL
    if (QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        if (auto *ls = LayerShellQt::Window::get(window)) {
            m_layerShell = true;
            ls->setAnchors(LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop | LayerShellQt::Window::AnchorLeft));
            ls->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
            // -1: margins are measured from the monitor's real corner, so drag maths is exact.
            ls->setExclusiveZone(-1);
            ls->setScope(QStringLiteral("necos-miniplayer"));
            ls->setActivateOnShow(false);
            ls->setScreen(targetScreen());
            applyLayer();
        }
    }
#endif

    if (!m_layerShell) {
        connect(window, &QWindow::xChanged, this, &OverlayController::followWindow);
        connect(window, &QWindow::yChanged, this, &OverlayController::followWindow);
    }
    connect(window, &QWindow::screenChanged, this, [this] {
        // Qt 6.8 may name the new monitor before the new place: clamped to the old one, the player
        // would be sent back. (One whose monitor is gone keeps its place, on the one that is left.)
        if (targetScreen() && targetScreen()->name() == m_screenName)
            followWindow();
        clampToScreen();
    }, Qt::QueuedConnection);
    connect(window, &QWindow::widthChanged, this, &OverlayController::clampToScreen);
    connect(window, &QWindow::heightChanged, this, &OverlayController::clampToScreen);
    connect(window, &QWindow::visibleChanged, this, [this](bool v) {
        if (v)
            QTimer::singleShot(0, this, &OverlayController::applyBlur);
        updateTrayTooltip();
    });

    if (m_pos.x() < 0)
        resetPosition();
    else
        clampToScreen();
    emit attachedChanged();
}

// Native windows can also be moved by the system (e.g. keyboard move): keep track.
void OverlayController::followWindow()
{
    if (m_layerShell || !m_window || !m_window->isVisible() || m_dragging || !targetScreen())
        return;
    if (m_window->position() == targetScreen()->geometry().topLeft() + m_pos)
        return; // our own move, even if the player spans two monitors
    QScreen *s = screenFor(m_window->geometry());
    m_pos = m_window->position() - s->geometry().topLeft();
    standOn(s);
    m_saveTimer.start();
}

void OverlayController::applyLayer()
{
#ifdef HAVE_LAYERSHELL
    // "Top" stays above normal windows but under fullscreen ones (games, videos);
    // "Overlay" is above everything.
    if (m_layerShell && m_window)
        LayerShellQt::Window::get(m_window)->setLayer(m_aboveFullscreen ? LayerShellQt::Window::LayerOverlay
                                                                        : LayerShellQt::Window::LayerTop);
#endif
}

void OverlayController::applyPosition()
{
    if (!m_window)
        return;
#ifdef HAVE_LAYERSHELL
    if (m_layerShell) {
        LayerShellQt::Window::get(m_window)->setMargins(QMargins(m_pos.x(), m_pos.y(), 0, 0));
        return;
    }
#endif
    m_window->setPosition(targetScreen()->geometry().topLeft() + m_pos);
}

QPoint OverlayController::clampInto(const QRect &window, const QRect &screen)
{
    return QPoint(qBound(screen.left(), window.left(), qMax(screen.left(), screen.right() + 1 - window.width())),
                  qBound(screen.top(), window.top(), qMax(screen.top(), screen.bottom() + 1 - window.height())));
}

QPoint OverlayController::snapToEdges(const QRect &w, const QRect &screen, int threshold, int margin)
{
    QPoint p = w.topLeft();
    const int left = screen.left() + margin, top = screen.top() + margin;
    const int right = screen.right() + 1 - margin - w.width(), bottom = screen.bottom() + 1 - margin - w.height();
    if (std::abs(p.x() - left) <= threshold)
        p.setX(left);
    else if (std::abs(p.x() - right) <= threshold)
        p.setX(right);
    if (std::abs(p.y() - top) <= threshold)
        p.setY(top);
    else if (std::abs(p.y() - bottom) <= threshold)
        p.setY(bottom);
    return p;
}

void OverlayController::clampToScreen()
{
    if (!m_window || m_dragging || !targetScreen())
        return;
    // Both sizes are in Qt's logical pixels, even when the monitors use different scales.
    const QRect bounds(QPoint(), targetScreen()->geometry().size());
    const QPoint clamped = clampInto(QRect(m_pos, m_window->size()), bounds);
    if (clamped != m_pos) {
        m_pos = clamped;
        m_saveTimer.start();
    }
    applyPosition(); // the screen's origin may have moved too
}

void OverlayController::resetPosition()
{
    QScreen *screen = targetScreen();
    const int w = m_window ? m_window->width() : 360;
    const QRect avail = screen->availableGeometry().intersected(screen->geometry());
    m_pos = QPoint(avail.right() + 1 - w - 24, avail.top() + 24) - screen->geometry().topLeft();
    standOn(screen);
    clampToScreen();
    m_saveTimer.start();
}

void OverlayController::applyScreen()
{
    if (!m_window)
        return;
    QScreen *screen = targetScreen();
    standOn(screen);
#ifdef HAVE_LAYERSHELL
    if (m_layerShell) {
        // A layer surface lives on one monitor: moving it means recreating it there.
        const bool wasVisible = m_window->isVisible();
        if (wasVisible)
            m_window->hide();
        LayerShellQt::Window::get(m_window)->setScreen(screen);
        m_window->setScreen(screen);
        clampToScreen();
        if (wasVisible)
            m_window->show();
        return;
    }
#endif
    m_window->setScreen(screen);
    clampToScreen();
}

void OverlayController::setScreenName(const QString &name)
{
    if (name == m_screenName && m_window && m_window->screen() == targetScreen())
        return;
    m_screenName = name;
    emit screenNameChanged();
    applyScreen();
    m_saveTimer.start();
}

// -----------------------------------------------------------------------------------------------
// Dragging

void OverlayController::beginDrag(qreal sceneX, qreal sceneY)
{
    if (!m_window || m_locked || m_dragging)
        return;
    if (!m_layerShell && QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        // Plain Wayland window: only the compositor may move it.
        m_window->startSystemMove();
        return;
    }
    clearGhosts(); // a previous drop may still be fading out
    m_dragStartScene = QPointF(sceneX, sceneY);
    m_dragOrigin = globalTopLeft();
    m_dragCurrent = m_dragOrigin;
    if (m_layerShell) {
        // Snapshot of the player, drawn by a ghost while the real window stays put. Ghosts are
        // created only on the monitors the drag gets close to (see ensureGhostsNear).
        if (auto *quick = qobject_cast<QQuickWindow *>(m_window.data()))
            m_dragImage = quick->grabWindow();
        if (m_dragImage.isNull())
            return;
        m_dragImage.setDevicePixelRatio(m_window->devicePixelRatio());
        auto *home = new DragGhost(targetScreen(), m_dragImage);
        home->setGlobalPos(m_dragOrigin);
        // Hide the real player only once its stand-in is really on screen.
        home->setOnFirstFrame([this] {
            if (m_dragging)
                setGhosted(true);
        });
        home->show();
        m_ghosts << home;
    } else {
        m_dragOffset = QCursor::pos() - m_window->position();
    }
    m_dragging = true;
    emit draggingChanged();
}

void OverlayController::updateDrag(qreal sceneX, qreal sceneY)
{
    if (!m_dragging || !m_window)
        return;
    QPoint target = m_layerShell ? m_dragOrigin + (QPointF(sceneX, sceneY) - m_dragStartScene).toPoint()
                                 : QCursor::pos() - m_dragOffset;
    const QRect rect(target, m_window->size());
    target = snapToEdges(rect, screenFor(rect)->geometry(), 18, 12);
    m_dragCurrent = target;
    if (m_layerShell) {
        ensureGhostsNear(QRect(target, m_window->size()));
        for (auto *g : std::as_const(m_ghosts))
            g->setGlobalPos(target);
    } else {
        m_window->setPosition(target);
    }
}

void OverlayController::endDrag(qreal sceneX, qreal sceneY)
{
    if (!m_dragging)
        return;
    updateDrag(sceneX, sceneY);
    finishDrag();
}

void OverlayController::finishDrag()
{
    const QRect rect(m_dragCurrent, m_window ? m_window->size() : QSize(1, 1));
    QScreen *screen = screenFor(rect);
    const QRect g = screen->geometry();
    const bool screenChanged = screen != targetScreen();
    m_screenName = screen->name();
    m_pos = clampInto(rect, g) - g.topLeft();
    m_dragging = false;
    if (screenChanged) {
        emit screenNameChanged();
        applyScreen();
    } else {
        applyPosition();
    }
    emit draggingChanged();
    m_saveTimer.start();
    if (m_ghosts.isEmpty())
        return;
    // The ghosts go away only after the real player has drawn itself at the new place (no blink).
    setGhosted(false);
    if (auto *quick = qobject_cast<QQuickWindow *>(m_window.data())) {
        disconnect(m_frameWait);
        m_frameWait = connect(quick, &QQuickWindow::frameSwapped, this, [this] {
            disconnect(m_frameWait);
            QTimer::singleShot(40, this, &OverlayController::clearGhosts);
        });
        quick->update();
    }
    QTimer::singleShot(600, this, [this] { // safety net (e.g. the window is hidden meanwhile)
        if (!m_dragging)
            clearGhosts();
    });
}

void OverlayController::ensureGhostsNear(const QRect &rect)
{
    // A layer surface takes a few frames to appear, so a monitor gets its ghost a little before
    // the player actually crosses over to it.
    for (QScreen *s : QGuiApplication::screens()) {
        if (!s->geometry().adjusted(-160, -160, 160, 160).intersects(rect))
            continue;
        const bool has = std::any_of(m_ghosts.cbegin(), m_ghosts.cend(), [s](DragGhost *g) { return g->screen() == s; });
        if (has)
            continue;
        auto *ghost = new DragGhost(s, m_dragImage);
        ghost->setGlobalPos(rect.topLeft());
        ghost->show();
        m_ghosts << ghost;
    }
}

void OverlayController::clearGhosts()
{
    disconnect(m_frameWait);
    qDeleteAll(m_ghosts);
    m_ghosts.clear();
    m_dragImage = QImage();
    setGhosted(false);
}

void OverlayController::setGhosted(bool on)
{
    if (on == m_ghosted)
        return;
    m_ghosted = on;
    applyBlur(); // no blurred patch left behind where the player was
    emit ghostedChanged();
}

void OverlayController::setCollapsed(bool on, qreal expandedW, qreal expandedH, qreal bubbleW, qreal bubbleH)
{
    if (on == m_collapsed)
        return;
    const QSize from = on ? QSizeF(expandedW, expandedH).toSize() : QSizeF(bubbleW, bubbleH).toSize();
    const QSize to = on ? QSizeF(bubbleW, bubbleH).toSize() : QSizeF(expandedW, expandedH).toSize();
    const QRect rect(globalTopLeft(), from);
    QScreen *screen = screenFor(rect);
    const QRect g = screen->geometry();
    QPoint p = rect.topLeft();
    // Keep the corner that is nearest to the screen edge in place.
    if (rect.center().x() > g.center().x())
        p.setX(rect.right() + 1 - to.width());
    if (rect.center().y() > g.center().y())
        p.setY(rect.bottom() + 1 - to.height());
    m_pos = clampInto(QRect(p, to), g) - g.topLeft();
    standOn(screen);
    m_collapsed = on;
    QSettings().setValue(QStringLiteral("overlay/collapsed"), on);
    applyPosition();
    emit collapsedChanged();
    m_saveTimer.start();
}

// -----------------------------------------------------------------------------------------------
// Settings

void OverlayController::setShown(bool on)
{
    if (on == m_shown)
        return;
    m_shown = on;
    emit shownChanged();
    updateTrayTooltip();
}

// On the screen, or only away while something else fills it.
bool OverlayController::inSight() const
{
    return m_shown && (!m_window || m_window->isVisible() || m_fullscreenActive);
}

void OverlayController::toggleShown()
{
    if (m_shown && !inSight())
        flash(); // away because nothing plays: whoever asks for it wants to see it
    else
        setShown(!m_shown);
}

void OverlayController::flash()
{
    setShown(true);
    emit attentionRequested();
}

void OverlayController::graphicsFailed(const QString &details)
{
    if (std::exchange(m_graphicsFailed, true))
        return; // every window has the same trouble
    qCritical("%s", qPrintable(details));
    if (QGuiApplication::platformName() == QLatin1String("offscreen")) {
        QCoreApplication::exit(1); // nobody to tell
        return;
    }
    auto *box = new QMessageBox(QMessageBox::Critical, QApplication::applicationDisplayName(),
                                tr("The graphics of this computer could not be started, so the player can't be drawn."));
    box->setInformativeText(tr("Updating the graphics driver usually solves it."));
    box->setDetailedText(details);
    box->setAttribute(Qt::WA_DeleteOnClose);
    connect(box, &QMessageBox::finished, qApp, [] { QCoreApplication::exit(1); });
    box->show();
}

void OverlayController::setLocked(bool on)
{
    if (on == m_locked)
        return;
    m_locked = on;
    QSettings().setValue(QStringLiteral("overlay/locked"), on);
    emit lockedChanged();
}

void OverlayController::setClickThrough(bool on)
{
    if (on == m_clickThrough)
        return;
    m_clickThrough = on;
    QSettings().setValue(QStringLiteral("overlay/clickThrough"), on);
    if (m_window)
        m_window->setFlag(Qt::WindowTransparentForInput, on);
    emit clickThroughChanged();
}

void OverlayController::setHideWhenIdle(bool on)
{
    if (on == m_hideWhenIdle)
        return;
    m_hideWhenIdle = on;
    QSettings().setValue(QStringLiteral("overlay/hideWhenIdle"), on);
    emit hideWhenIdleChanged();
}

void OverlayController::setFreezeWhenPaused(bool on)
{
    if (on == m_freezeWhenPaused)
        return;
    m_freezeWhenPaused = on;
    QSettings().setValue(QStringLiteral("overlay/freezeWhenPaused"), on);
    emit freezeWhenPausedChanged();
}

void OverlayController::setChromeMode(const QString &mode)
{
    static const QStringList modes = {QStringLiteral("auto"), QStringLiteral("doubleclick"), QStringLiteral("hover"), QStringLiteral("never")};
    if (mode == m_chromeMode || !modes.contains(mode))
        return;
    m_chromeMode = mode;
    QSettings().setValue(QStringLiteral("overlay/chrome"), mode);
    emit chromeModeChanged();
}

void OverlayController::setOnlyWithMusic(bool on)
{
    if (on == m_onlyWithMusic)
        return;
    m_onlyWithMusic = on;
    QSettings().setValue(QStringLiteral("overlay/onlyWithMusic"), on);
    emit onlyWithMusicChanged();
}

QSizeF OverlayController::playerSize(const QString &skinId) const
{
    const QVariant v = QSettings().value(QStringLiteral("sizes/") + QString(skinId).replace(QLatin1Char('/'), QLatin1Char('_')));
    return v.isValid() ? v.toSizeF() : QSizeF();
}

void OverlayController::setPlayerSize(const QString &skinId, qreal width, qreal height)
{
    QSettings().setValue(QStringLiteral("sizes/") + QString(skinId).replace(QLatin1Char('/'), QLatin1Char('_')), QSizeF(width, height));
}

void OverlayController::setAboveFullscreen(bool on)
{
    if (on == m_aboveFullscreen)
        return;
    m_aboveFullscreen = on;
    QSettings().setValue(QStringLiteral("overlay/aboveFullscreen"), on);
    applyLayer();
#ifdef Q_OS_WIN
    if (on) {
        m_fullscreenPoll.stop();
        if (m_fullscreenActive) {
            m_fullscreenActive = false;
            emit fullscreenActiveChanged();
        }
    } else {
        m_fullscreenPoll.start();
    }
#endif
    emit aboveFullscreenChanged();
}

void OverlayController::pollFullscreen()
{
#ifdef Q_OS_WIN
    const QWindow *front = QGuiApplication::focusWindow();
    if (front && front->objectName() == QLatin1String("ScreenPane"))
        return; // ours: a color is being taken from the screen
    QUERY_USER_NOTIFICATION_STATE state{};
    bool full = false;
    if (SUCCEEDED(SHQueryUserNotificationState(&state)))
        full = state == QUNS_RUNNING_D3D_FULL_SCREEN || state == QUNS_BUSY || state == QUNS_PRESENTATION_MODE;
    if (full != m_fullscreenActive) {
        m_fullscreenActive = full;
        emit fullscreenActiveChanged();
    }
#endif
}

void OverlayController::setScale(double s)
{
    s = qBound(0.4, s, 3.0);
    if (qFuzzyCompare(s, m_scale))
        return;
    m_scale = s;
    QSettings().setValue(QStringLiteral("overlay/scale"), s);
    emit scaleChanged();
}

void OverlayController::setPlayerOpacity(double o)
{
    o = qBound(0.15, o, 1.0);
    if (qFuzzyCompare(o, m_opacity))
        return;
    m_opacity = o;
    QSettings().setValue(QStringLiteral("overlay/opacity"), o);
    emit playerOpacityChanged();
}

QString OverlayController::autostartPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart/necos-miniplayer.desktop");
}

// One argument of a desktop entry's Exec key, quoted as the spec says: inside the quotes, double
// quotes, backticks, dollar signs and backslashes get a backslash, % is doubled (field codes), and
// then the whole value gets the usual string escapes (which double every backslash again).
QString OverlayController::desktopExecArgument(const QString &arg)
{
    QString quoted;
    for (const QChar c : arg) {
        if (c == QLatin1Char('"') || c == QLatin1Char('`') || c == QLatin1Char('$') || c == QLatin1Char('\\'))
            quoted += QLatin1Char('\\');
        quoted += c;
        if (c == QLatin1Char('%'))
            quoted += c;
    }
    QString out = QStringLiteral("\"");
    for (const QChar c : std::as_const(quoted)) {
        if (c == QLatin1Char('\\'))
            out += QStringLiteral("\\\\");
        else if (c == QLatin1Char('\n'))
            out += QStringLiteral("\\n");
        else if (c == QLatin1Char('\t'))
            out += QStringLiteral("\\t");
        else if (c == QLatin1Char('\r'))
            out += QStringLiteral("\\r");
        else
            out += c;
    }
    return out + QLatin1Char('"');
}

namespace {
#ifdef Q_OS_WIN
// What Windows starts with the computer, for this user.
constexpr char runKey[] = "HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run";
QString runName() { return QStringLiteral("NecosMiniplayer"); }
QString runCommand()
{
    return QLatin1Char('"') + QDir::toNativeSeparators(QCoreApplication::applicationFilePath()) + QStringLiteral("\" --tray");
}
#endif
// The program of an Exec value and how many characters it takes: desktopExecArgument undone.
std::pair<QString, int> execProgram(const QString &value)
{
    QString program;
    const bool quoted = value.startsWith(QLatin1Char('"'));
    // The string escape and the quoting escape are both backslashes: one character of the
    // program is `x`, `\\x` (string level) or, quoted, `\\\\x` for x = \ and `\\x` for " ` $.
    int i = quoted ? 1 : 0;
    auto next = [&value, &i]() -> QChar { // one character after the string escapes
        QChar c = value.at(i++);
        if (c == QLatin1Char('\\') && i < value.size()) {
            c = value.at(i++);
            if (c == QLatin1Char('n'))
                return QLatin1Char('\n');
            if (c == QLatin1Char('t'))
                return QLatin1Char('\t');
            if (c == QLatin1Char('r'))
                return QLatin1Char('\r');
            if (c == QLatin1Char('s'))
                return QLatin1Char(' ');
        }
        return c;
    };
    while (i < value.size()) {
        if (quoted ? value.at(i) == QLatin1Char('"') : value.at(i) == QLatin1Char(' ')) {
            i += quoted ? 1 : 0;
            break;
        }
        QChar c = next();
        if (quoted && c == QLatin1Char('\\') && i < value.size())
            c = next();
        if (c == QLatin1Char('%') && i < value.size() && value.at(i) == QLatin1Char('%'))
            ++i;
        program += c;
    }
    return {program, i};
}
} // namespace

void OverlayController::repairAutostart()
{
#ifdef Q_OS_WIN
    QSettings run(QLatin1String(runKey), QSettings::NativeFormat);
    const QString command = run.value(runName()).toString().trimmed();
    const bool bare = command.count(QLatin1Char('"')) == 2 && command.endsWith(QLatin1Char('"')); // as 1.4 wrote it
    if (bare && startsProgram(command, QCoreApplication::applicationFilePath()))
        run.setValue(runName(), runCommand());
#else
    QFile f(autostartPath());
    if (!f.open(QIODevice::ReadOnly) || f.size() > 64 * 1024)
        return;
    QStringList lines = QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'));
    f.close();
    for (QString &line : lines) {
        if (!line.startsWith(QLatin1String("Exec=")))
            continue;
        const auto [program, length] = execProgram(line.mid(5));
        // A mount still there belongs to a running copy: it vanishes with it all the same.
        const bool mount = !AppInfo::appImage().isEmpty() && program.startsWith(QLatin1String("/tmp/.mount_"));
        const bool gone = program.startsWith(QLatin1Char('/')) && (mount || !QFile::exists(program));
        const QString options = line.mid(5 + length);
        const bool bare = options.trimmed().isEmpty();
        if (!gone && !(bare && QFileInfo(program) == QFileInfo(AppInfo::programPath())))
            return;
        line = QStringLiteral("Exec=") + desktopExecArgument(AppInfo::programPath()) + (bare ? QStringLiteral(" --tray") : options);
        writeWholeFile(autostartPath(), lines.join(QLatin1Char('\n')).toUtf8());
        return;
    }
#endif
}

bool OverlayController::startsProgram(QString command, const QString &program)
{
    command = command.trimmed();
    if (command.startsWith(QLatin1Char('"'))) {
        const auto end = command.indexOf(QLatin1Char('"'), 1); // (the options come after it)
        command = command.mid(1, end < 0 ? -1 : end - 1);
    }
    return command.replace(QLatin1Char('\\'), QLatin1Char('/')).compare(program, Qt::CaseInsensitive) == 0;
}

bool OverlayController::autostart() const
{
#ifdef Q_OS_WIN
    const QSettings run(QLatin1String(runKey), QSettings::NativeFormat);
    return startsProgram(run.value(runName()).toString(), QCoreApplication::applicationFilePath());
#else
    return QFile::exists(autostartPath());
#endif
}

void OverlayController::setAutostart(bool on)
{
    if (on == autostart())
        return;
#ifdef Q_OS_WIN
    QSettings run(QLatin1String(runKey), QSettings::NativeFormat);
    if (on)
        run.setValue(runName(), runCommand());
    else
        run.remove(runName());
#else
    if (on) {
        QDir().mkpath(QFileInfo(autostartPath()).path());
        QFile f(autostartPath());
        if (f.open(QIODevice::WriteOnly)) {
            f.write(QStringLiteral("[Desktop Entry]\nType=Application\nName=Neco's Miniplayer\nIcon=necos-miniplayer\n"
                                   "Exec=%1 --tray\nX-GNOME-Autostart-enabled=true\n")
                        .arg(desktopExecArgument(AppInfo::programPath()))
                        .toUtf8());
        }
    } else {
        QFile::remove(autostartPath());
    }
#endif
    emit autostartChanged();
}

// -----------------------------------------------------------------------------------------------
// Global shortcut

void OverlayController::initGlobalShortcut()
{
    if (m_shortcut)
        return;
    m_shortcut = new GlobalShortcut(QStringLiteral("toggle-player"), tr("Show or hide the player"),
                                    QKeySequence(QStringLiteral("Ctrl+Alt+M")), this);
    connect(m_shortcut, &GlobalShortcut::activated, this, &OverlayController::toggleShown);
    emit toggleShortcutChanged();
}

QString OverlayController::toggleShortcut() const
{
    return m_shortcut ? m_shortcut->sequence().toString(QKeySequence::PortableText) : QString();
}

void OverlayController::setToggleShortcut(const QString &sequence)
{
    if (!m_shortcut)
        return;
    m_shortcut->setSequence(QKeySequence::fromString(sequence, QKeySequence::PortableText));
    emit toggleShortcutChanged();
}

bool OverlayController::shortcutSupported() const
{
    return m_shortcut && m_shortcut->isSupported();
}

// -----------------------------------------------------------------------------------------------
// Glass (blur what is behind) — KWin

QRegion OverlayController::regionFromMask(const QImage &source, const QPoint &offset, double scale)
{
    if (source.isNull())
        return {};
    const QImage img = source.convertToFormat(QImage::Format_ARGB32);
    QRegion region;
    // Walk row by row collecting opaque runs; identical consecutive rows merge into one rectangle.
    QList<QPair<int, int>> prevRuns;
    int prevStart = 0;
    auto flush = [&](int endY) {
        for (const auto &r : std::as_const(prevRuns)) {
            const QRectF rf(r.first * scale, prevStart * scale, (r.second - r.first) * scale, (endY - prevStart) * scale);
            region += rf.toAlignedRect().translated(offset);
        }
    };
    for (int y = 0; y < img.height(); ++y) {
        QList<QPair<int, int>> runs;
        const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        int start = -1;
        for (int x = 0; x <= img.width(); ++x) {
            const bool on = x < img.width() && qAlpha(line[x]) > 24;
            if (on && start < 0)
                start = x;
            else if (!on && start >= 0) {
                runs.append({start, x});
                start = -1;
            }
        }
        if (runs != prevRuns) {
            flush(y);
            prevRuns = runs;
            prevStart = y;
        }
    }
    flush(img.height());
    return region;
}

void OverlayController::setBlurMasks(const QVariantList &masks)
{
    QRegion region;
    for (const auto &v : masks) {
        const auto m = v.toMap();
        const QImage img = m.value(QStringLiteral("image")).value<QImage>();
        if (img.isNull())
            continue;
        const double logicalW = m.value(QStringLiteral("w")).toDouble();
        const double factor = (logicalW > 0 ? logicalW / img.width() : 1.0) * m_scale;
        const QPoint offset(qRound(m.value(QStringLiteral("x")).toDouble() * m_scale), qRound(m.value(QStringLiteral("y")).toDouble() * m_scale));
        region += regionFromMask(img, offset, factor);
    }
    m_blurRegion = region;
    applyBlur();
}

void OverlayController::applyBlur()
{
#ifdef HAVE_KWINDOWSYSTEM
    if (m_window && m_window->isVisible())
        KWindowEffects::enableBlurBehind(m_window, !m_ghosted && !m_blurRegion.isEmpty(), m_blurRegion);
#endif
}

void OverlayController::showBehindEverything(QWindow *window)
{
    if (!window || window->isVisible())
        return;
#ifdef HAVE_LAYERSHELL
    if (QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        if (auto *ls = LayerShellQt::Window::get(window)) {
            ls->setLayer(LayerShellQt::Window::LayerBottom);
            ls->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
            ls->setActivateOnShow(false);
            ls->setScope(QStringLiteral("necos-miniplayer-snapshot"));
            // Anchored to a corner, the compositor honours our size (unanchored it picks its own).
            ls->setAnchors(LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop | LayerShellQt::Window::AnchorLeft));
            ls->setDesiredSize(window->size());
            auto follow = [ls, window] { ls->setDesiredSize(window->size()); };
            connect(window, &QWindow::widthChanged, ls, follow);
            connect(window, &QWindow::heightChanged, ls, follow);
        }
    }
#endif
    window->setFlag(Qt::WindowDoesNotAcceptFocus, true);
    window->show();
}

// -----------------------------------------------------------------------------------------------
// Tray

void OverlayController::initTray()
{
    if (m_tray)
        return;
    if (!QSystemTrayIcon::isSystemTrayAvailable()) {
        // Started with the computer, the panel may still be on its way.
        if (++m_trayTries < 40)
            QTimer::singleShot(3000, this, &OverlayController::initTray);
        return;
    }
    m_tray = new QSystemTrayIcon(QGuiApplication::windowIcon(), this);
    if (!m_menu)
        buildMenu();
    m_tray->setContextMenu(m_menu);
    updateTrayTooltip();
    connect(m_tray, &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason r) {
        if (r == QSystemTrayIcon::Trigger)
            toggleShown(); // left click: show/hide the player
        else if (r == QSystemTrayIcon::DoubleClick)
            emit galleryRequested();
        else if (r == QSystemTrayIcon::MiddleClick && MediaController::instance())
            MediaController::instance()->playPause();
    });
    if (auto *media = MediaController::instance()) {
        connect(media, &MediaController::metadataChanged, this, &OverlayController::updateTrayTooltip);
        connect(media, &MediaController::statusChanged, this, &OverlayController::updateTrayTooltip);
    }
    m_tray->show();
}

void OverlayController::updateTrayTooltip()
{
    if (!m_tray)
        return;
    QString tip = QStringLiteral("Neco's Miniplayer");
    if (auto *media = MediaController::instance(); media && !media->title().isEmpty())
        tip += QLatin1Char('\n') + media->title() + (media->artist().isEmpty() ? QString() : QStringLiteral(" — ") + media->artist());
    tip += QLatin1Char('\n') + (inSight() ? tr("Click to hide the player") : tr("Click to show the player"));
    tip.replace(QLatin1Char('<'), QChar(0x2039)); // some desktops read the tooltip as HTML: a title must stay text
    m_tray->setToolTip(tip);
}

// A name in a menu: its "&" would mark the next letter as a shortcut, and vanish.
static QString asIs(QString name)
{
    return name.replace(QLatin1Char('&'), QLatin1String("&&"));
}

void OverlayController::buildMenu()
{
    auto *old = m_menu;
    m_menu = new QMenu;

    auto *toggle = m_menu->addAction(tr("Show player"));
    toggle->setCheckable(true);
    connect(toggle, &QAction::triggered, this, &OverlayController::toggleShown);
    auto *bubble = m_menu->addAction(tr("Shrink to a bubble"));
    bubble->setCheckable(true);
    connect(bubble, &QAction::triggered, this, &OverlayController::collapseToggleRequested);
    auto *skinsMenu = m_menu->addMenu(tr("Switch player"));
    auto *openApp = m_menu->addAction(tr("Open the music app"));
    connect(openApp, &QAction::triggered, this, [] {
        if (auto *media = MediaController::instance())
            media->raise();
    });
    // The song on the player: copy its name, or look it up on another service.
    auto *song = m_menu->addMenu(tr("This song"));
    auto *copySong = song->addAction(tr("Copy its name"));
    connect(copySong, &QAction::triggered, this, [] {
        if (auto *media = MediaController::instance())
            QGuiApplication::clipboard()->setText(media->songText());
    });
    song->addSeparator();
    for (const auto &[site, label] : {std::pair{QStringLiteral("spotify"), tr("Find it on Spotify")},
                                      std::pair{QStringLiteral("ytmusic"), tr("Find it on YouTube Music")},
                                      std::pair{QStringLiteral("youtube"), tr("Find it on YouTube")}}) {
        connect(song->addAction(label), &QAction::triggered, this, [where = site] {
            if (auto *media = MediaController::instance())
                media->searchSong(where);
        });
    }
    // Its lyrics: a timing that runs ahead or behind, fixed for this song only; or another look.
    song->addSeparator();
    auto *lyricsMenu = song->addMenu(tr("Lyrics"));
    auto *earlier = lyricsMenu->addAction(tr("Show them 0.25 s earlier"));
    connect(earlier, &QAction::triggered, this, [] {
        if (auto *l = Lyrics::instance())
            l->adjustSongOffset(-250);
    });
    auto *later = lyricsMenu->addAction(tr("Show them 0.25 s later"));
    connect(later, &QAction::triggered, this, [] {
        if (auto *l = Lyrics::instance())
            l->adjustSongOffset(250);
    });
    auto *resetTiming = lyricsMenu->addAction(tr("Original timing"));
    connect(resetTiming, &QAction::triggered, this, [] {
        if (auto *l = Lyrics::instance())
            l->resetSongOffset();
    });
    lyricsMenu->addSeparator();
    auto *searchAgain = lyricsMenu->addAction(tr("Search for them again"));
    connect(searchAgain, &QAction::triggered, this, [] {
        if (auto *l = Lyrics::instance())
            l->searchAgain();
    });
    auto *sleep = m_menu->addMenu(tr("Sleep timer"));
    m_menu->addSeparator();
    m_menu->addAction(tr("My players…"), this, &OverlayController::galleryRequested);
    m_menu->addAction(tr("Liked songs…"), this, &OverlayController::likedRequested);
    m_menu->addAction(tr("Edit player…"), this, &OverlayController::editorRequested);
    m_menu->addAction(tr("Settings…"), this, &OverlayController::settingsRequested);
    // Only in builds that were given a support link.
    if (!AppInfo::supportUrl().isEmpty())
        m_menu->addAction(tr("Support Neco ♥"), this, [] { QDesktopServices::openUrl(QUrl(AppInfo::supportUrl())); });
    m_menu->addSeparator();
    auto *lock = m_menu->addAction(tr("Lock position"));
    lock->setCheckable(true);
    connect(lock, &QAction::toggled, this, &OverlayController::setLocked);
    auto *through = m_menu->addAction(tr("Click-through (ignore the mouse)"));
    through->setCheckable(true);
    connect(through, &QAction::toggled, this, &OverlayController::setClickThrough);
    auto *idle = m_menu->addAction(tr("Hide when nothing is playing"));
    idle->setCheckable(true);
    connect(idle, &QAction::toggled, this, &OverlayController::setHideWhenIdle);
    auto *source = m_menu->addMenu(tr("Music source"));
    auto *screenMenu = m_menu->addMenu(tr("Monitor"));
    m_menu->addAction(tr("Move to the corner"), this, &OverlayController::resetPosition);
    m_menu->addSeparator();
    m_menu->addAction(tr("Quit"), this, &OverlayController::quitRequested);

    connect(m_menu, &QMenu::aboutToShow, this, [=] {
        const QSignalBlocker b1(toggle), b2(lock), b3(through), b4(idle), b5(bubble);
        toggle->setChecked(inSight());
        bubble->setChecked(m_collapsed);
        lock->setChecked(m_locked);
        through->setChecked(m_clickThrough);
        idle->setChecked(m_hideWhenIdle);

        openApp->setEnabled(MediaController::instance() && MediaController::instance()->available());
        song->setEnabled(MediaController::instance() && !MediaController::instance()->songText().isEmpty());
        {
            const Lyrics *l = Lyrics::instance();
            lyricsMenu->setEnabled(l && l->online() && l->hasSong());
            const int off = l ? l->songOffset() : 0;
            resetTiming->setEnabled(off != 0);
            const QString secs = QLocale().toString(std::abs(off) / 1000.0, 'f', 2);
            resetTiming->setText(off == 0 ? tr("Original timing") : off > 0 ? tr("Original timing (now %1 s later)").arg(secs)
                                                                            : tr("Original timing (now %1 s earlier)").arg(secs));
        }
        sleep->clear();
        if (auto *media = MediaController::instance()) {
            const int left = media->sleepMinutes();
            auto *off = sleep->addAction(left > 0 ? tr("Off (%n min left)", nullptr, left) : tr("Off"));
            off->setCheckable(true);
            off->setChecked(left == 0);
            connect(off, &QAction::triggered, this, [] { MediaController::instance()->setSleepTimer(0); });
            for (const int m : {15, 30, 60, 90}) {
                auto *a = sleep->addAction(tr("Pause the music in %n minutes", nullptr, m));
                connect(a, &QAction::triggered, this, [m] { MediaController::instance()->setSleepTimer(m); });
            }
        }
        skinsMenu->clear();
        if (auto *skins = SkinManager::instance()) {
            // Only your starred players (and the one in use): the list stays short however many
            // players you have. Until you star any, a few suggestions to try.
            const QStringList suggested = skins->favorites().isEmpty() ? SkinManager::suggestedPlayers() : QStringList();
            for (const auto &v : skins->listSkins()) {
                const auto m = v.toMap();
                if (!m.value(QStringLiteral("favorite")).toBool() && !m.value(QStringLiteral("active")).toBool()
                    && !suggested.contains(m.value(QStringLiteral("id")).toString()))
                    continue;
                auto *a = skinsMenu->addAction(asIs(m.value(QStringLiteral("displayName")).toString()));
                a->setCheckable(true);
                a->setChecked(m.value(QStringLiteral("active")).toBool());
                connect(a, &QAction::triggered, this, [this, id = m.value(QStringLiteral("id")).toString()] {
                    if (auto *skins = SkinManager::instance())
                        skins->setActiveSkinId(id);
                    setShown(true);
                });
            }
            skinsMenu->addSeparator();
            auto *more = skinsMenu->addAction(tr("Star players in My players to list them here…"));
            connect(more, &QAction::triggered, this, &OverlayController::galleryRequested);
        }

        source->clear();
        if (auto *media = MediaController::instance()) {
            auto *autoAct = source->addAction(tr("Automatic (whatever is playing)"));
            autoAct->setCheckable(true);
            autoAct->setChecked(media->preferredPlayer().isEmpty());
            connect(autoAct, &QAction::triggered, this, [] { MediaController::instance()->setPreferredPlayer({}); });
            const auto ids = media->players(), names = media->playerNames();
            for (int i = 0; i < ids.size(); ++i) {
                auto *a = source->addAction(asIs(names.value(i)));
                a->setCheckable(true);
                a->setChecked(media->preferredPlayer() == ids[i]);
                connect(a, &QAction::triggered, this, [id = ids[i]] { MediaController::instance()->setPreferredPlayer(id); });
            }
        }

        screenMenu->clear();
        for (const auto *s : QGuiApplication::screens()) {
            const QString label = s->model().isEmpty() ? s->name() : QStringLiteral("%1 — %2").arg(s->name(), s->model());
            auto *a = screenMenu->addAction(asIs(label));
            a->setCheckable(true);
            a->setChecked(targetScreen() == s);
            connect(a, &QAction::triggered, this, [this, name = s->name()] { setScreenName(name); });
        }
    });

    if (!m_menuStyle)
        m_menuStyle = new MenuStyle(this);
    m_menuStyle->dress(m_menu);

    if (m_tray)
        m_tray->setContextMenu(m_menu);
    delete old;
}

QPixmap OverlayController::menuPicture()
{
    if (!m_menu)
        buildMenu();
    emit m_menu->aboutToShow();
    m_menu->setActiveAction(m_menu->actions().at(1));
    m_menu->resize(m_menu->sizeHint()); // (whole: by itself it stops at two thirds of the screen)
    return m_menu->grab();
}

void OverlayController::showMenu(qreal sceneX, qreal sceneY)
{
    if (!m_window)
        return;
    if (!m_menu)
        buildMenu();
    // A real popup attached to the player (on Wayland: an xdg popup of the player's surface).
    m_menu->ensurePolished(); // before its window: a style that changes the window here left the next one blank on X11
    m_menu->winId();
    if (QWindow *handle = m_menu->windowHandle())
        handle->setTransientParent(m_window);
    m_menu->popup(m_window->mapToGlobal(QPointF(sceneX, sceneY)).toPoint());
}
