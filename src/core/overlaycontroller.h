#pragma once

#include <QImage>
#include <QList>
#include <QObject>
#include <QPixmap>
#include <QPoint>
#include <QPointer>
#include <QRegion>
#include <QSizeF>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class DragGhost;
class GlobalShortcut;
class MenuStyle;
class QJSEngine;
class QMenu;
class QQmlEngine;
class QScreen;
class QSystemTrayIcon;
class QWindow;

// Owns the floating player window: always on top (layer-shell on Wayland, topmost elsewhere),
// smooth dragging across monitors with edge snapping, collapse-to-bubble, tray icon, global
// shortcut, "show above fullscreen apps", click-through, autostart and the KDE glass effect.
class OverlayController : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Floating)
    QML_SINGLETON
    Q_PROPERTY(bool shown READ shown WRITE setShown NOTIFY shownChanged)
    Q_PROPERTY(bool collapsed READ collapsed NOTIFY collapsedChanged)
    Q_PROPERTY(bool locked READ locked WRITE setLocked NOTIFY lockedChanged)
    Q_PROPERTY(bool clickThrough READ clickThrough WRITE setClickThrough NOTIFY clickThroughChanged)
    Q_PROPERTY(bool hideWhenIdle READ hideWhenIdle WRITE setHideWhenIdle NOTIFY hideWhenIdleChanged)
    Q_PROPERTY(bool freezeWhenPaused READ freezeWhenPaused WRITE setFreezeWhenPaused NOTIFY freezeWhenPausedChanged)
    // Window buttons (shrink, hide, menu, resize): "auto" (the player decides, double click by
    // default), "doubleclick", "hover" or "never".
    Q_PROPERTY(QString chromeMode READ chromeMode WRITE setChromeMode NOTIFY chromeModeChanged)
    // Show the player only while music (from an allowed source) is playing or paused.
    Q_PROPERTY(bool onlyWithMusic READ onlyWithMusic WRITE setOnlyWithMusic NOTIFY onlyWithMusicChanged)
    Q_PROPERTY(bool aboveFullscreen READ aboveFullscreen WRITE setAboveFullscreen NOTIFY aboveFullscreenChanged)
    Q_PROPERTY(bool fullscreenActive READ fullscreenActive NOTIFY fullscreenActiveChanged)
    Q_PROPERTY(double scale READ scale WRITE setScale NOTIFY scaleChanged)
    Q_PROPERTY(double playerOpacity READ playerOpacity WRITE setPlayerOpacity NOTIFY playerOpacityChanged)
    Q_PROPERTY(bool autostart READ autostart WRITE setAutostart NOTIFY autostartChanged)
    Q_PROPERTY(QString screenName READ screenName WRITE setScreenName NOTIFY screenNameChanged)
    Q_PROPERTY(QStringList screens READ screens NOTIFY screensChanged)
    // The same monitors as people know them: "DP-1 — DELL U2720Q (2560 × 1440)".
    Q_PROPERTY(QStringList screenLabels READ screenLabels NOTIFY screensChanged)
    Q_PROPERTY(QString toggleShortcut READ toggleShortcut WRITE setToggleShortcut NOTIFY toggleShortcutChanged)
    Q_PROPERTY(bool shortcutSupported READ shortcutSupported CONSTANT)
    Q_PROPERTY(bool dragging READ dragging NOTIFY draggingChanged)
    // True while a drag ghost stands in for the player (layer-shell): the real one hides meanwhile.
    Q_PROPERTY(bool ghosted READ ghosted NOTIFY ghostedChanged)
    Q_PROPERTY(bool layerShell READ layerShell NOTIFY attachedChanged)
    Q_PROPERTY(bool blurSupported READ blurSupported NOTIFY attachedChanged)
    Q_PROPERTY(QString platform READ platform CONSTANT)

public:
    // No default argument on purpose (see MediaController).
    explicit OverlayController(QObject *parent);
    ~OverlayController() override;
    static OverlayController *instance() { return s_instance; }
    static OverlayController *create(QQmlEngine *, QJSEngine *);

    void attach(QWindow *window); // before the first show()
    void initTray();
    void initGlobalShortcut();

    bool shown() const { return m_shown; }
    void setShown(bool on);
    bool collapsed() const { return m_collapsed; }
    bool locked() const { return m_locked; }
    void setLocked(bool on);
    bool clickThrough() const { return m_clickThrough; }
    void setClickThrough(bool on);
    bool hideWhenIdle() const { return m_hideWhenIdle; }
    void setHideWhenIdle(bool on);
    bool freezeWhenPaused() const { return m_freezeWhenPaused; }
    void setFreezeWhenPaused(bool on);
    QString chromeMode() const { return m_chromeMode; }
    void setChromeMode(const QString &mode);
    bool onlyWithMusic() const { return m_onlyWithMusic; }
    void setOnlyWithMusic(bool on);
    bool aboveFullscreen() const { return m_aboveFullscreen; }
    void setAboveFullscreen(bool on);
    bool fullscreenActive() const { return m_fullscreenActive; }
    double scale() const { return m_scale; }
    void setScale(double s);
    double playerOpacity() const { return m_opacity; }
    void setPlayerOpacity(double o);
    bool autostart() const;
    void setAutostart(bool on);
    QString screenName() const { return m_screenName; }
    void setScreenName(const QString &name);
    QStringList screens() const;
    QStringList screenLabels() const;
    QString toggleShortcut() const;
    void setToggleShortcut(const QString &sequence);
    bool shortcutSupported() const;
    bool dragging() const { return m_dragging; }
    bool ghosted() const { return m_ghosted; }
    bool layerShell() const { return m_layerShell; }
    bool blurSupported() const;
    QString platform() const;

    QPoint position() const { return m_pos; }

    // Dragging: positions are in the overlay window's scene (logical) coordinates.
    Q_INVOKABLE void beginDrag(qreal sceneX, qreal sceneY);
    Q_INVOKABLE void updateDrag(qreal sceneX, qreal sceneY);
    Q_INVOKABLE void endDrag(qreal sceneX, qreal sceneY);
    Q_INVOKABLE void toggleShown();
    // "Where is it?": shows the player and makes it pulse for a moment.
    Q_INVOKABLE void flash();
    // Collapse to the bubble (or expand back), keeping the corner nearest to the screen edge put.
    Q_INVOKABLE void setCollapsed(bool on, qreal expandedW, qreal expandedH, qreal bubbleW, qreal bubbleH);
    Q_INVOKABLE void resetPosition();
    Q_INVOKABLE void moveToScreen(const QString &name) { setScreenName(name); }
    // The player's menu (same as the tray's), opened at a point of the player (scene coordinates).
    Q_INVOKABLE void showMenu(qreal sceneX, qreal sceneY);
    // Size chosen for a resizable player (by its id), or an invalid size if never resized.
    Q_INVOKABLE QSizeF playerSize(const QString &skinId) const;
    Q_INVOKABLE void setPlayerSize(const QString &skinId, qreal width, qreal height);
    // Real glass: `masks` = [{image, x, y, w}] in skin coordinates (unscaled).
    Q_INVOKABLE void setBlurMasks(const QVariantList &masks);
    // A window couldn't start the graphics: say so and leave, instead of vanishing without a word.
    Q_INVOKABLE void graphicsFailed(const QString &details);

    static QRegion regionFromMask(const QImage &mask, const QPoint &offset, double scale);
    static QPoint snapToEdges(const QRect &window, const QRect &screen, int threshold, int margin);
    static QPoint clampInto(const QRect &window, const QRect &screen);
    static bool startsProgram(QString command, const QString &program);
    static QString autostartPath();
    // An autostart entry naming a program that is gone (an AppImage's old mount, a renamed
    // AppImage) is pointed at this one (Linux). One without `--tray`, from a version that didn't
    // need it, would open a window every time the computer starts: it gets it.
    static void repairAutostart();
    static QString desktopExecArgument(const QString &arg); // Linux autostart: one quoted Exec argument
    // Shows a window behind every other window without taking focus (used by --snapshot/--render).
    void showBehindEverything(QWindow *window);
    QPixmap menuPicture(); // (--snapshot) the menu as it opens, with an entry under the mouse

signals:
    void shownChanged();
    void collapsedChanged();
    void collapseToggleRequested(); // tray "Collapse to bubble": QML knows the sizes
    void lockedChanged();
    void clickThroughChanged();
    void hideWhenIdleChanged();
    void freezeWhenPausedChanged();
    void chromeModeChanged();
    void onlyWithMusicChanged();
    void likedRequested();
    void aboveFullscreenChanged();
    void fullscreenActiveChanged();
    void scaleChanged();
    void playerOpacityChanged();
    void autostartChanged();
    void screenNameChanged();
    void screensChanged();
    void toggleShortcutChanged();
    void draggingChanged();
    void ghostedChanged();
    void attachedChanged();
    void quitRequested();
    void editorRequested();
    void galleryRequested();
    void settingsRequested();
    void attentionRequested(); // flash(): QML plays the pulse

private:
    bool inSight() const;
    QScreen *targetScreen() const;
    void standOn(const QScreen *screen);
    QScreen *screenFor(const QRect &rect) const;
    QPoint globalTopLeft() const;
    void savePosition();
    void applyScreen();
    void applyPosition();
    void applyLayer();
    void followWindow();
    void clampToScreen();
    void applyBlur();
    void finishDrag();
    void clearGhosts();
    void setGhosted(bool on);
    void ensureGhostsNear(const QRect &rect);
    void buildMenu();
    void updateTrayTooltip();
    void pollFullscreen();

    static OverlayController *s_instance;

    QPointer<QWindow> m_window;
    QSystemTrayIcon *m_tray = nullptr;
    int m_trayTries = 0;
    QMenu *m_menu = nullptr;
    MenuStyle *m_menuStyle = nullptr;
    GlobalShortcut *m_shortcut = nullptr;
    QTimer m_saveTimer;
    QTimer m_fullscreenPoll;
    QPoint m_pos{-1, -1}; // relative to the target screen's geometry
    QString m_screenName;
    QRegion m_blurRegion;
    bool m_layerShell = false;
    bool m_shown = true;
    bool m_collapsed = false;
    bool m_locked = false;
    bool m_clickThrough = false;
    bool m_hideWhenIdle = false;
    bool m_freezeWhenPaused = true;
    QString m_chromeMode = QStringLiteral("auto");
    bool m_onlyWithMusic = true;
    bool m_aboveFullscreen = false;
    bool m_fullscreenActive = false;
    double m_scale = 1.0;
    double m_opacity = 1.0;

    // Drag state
    bool m_dragging = false;
    bool m_ghosted = false;
    QMetaObject::Connection m_frameWait;
    QPointF m_dragStartScene;
    QPoint m_dragOrigin;
    QPoint m_dragOffset;
    QPoint m_dragCurrent;
    QList<DragGhost *> m_ghosts;
    bool m_graphicsFailed = false;
    QImage m_dragImage; // snapshot the ghosts draw
};
