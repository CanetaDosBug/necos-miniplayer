#include "appinfo.h"
#include "globalshortcut.h"
#include "overlaycontroller.h"
#include "windowwatch.h"

#include <QApplication>
#include <QCursor>
#include <QFile>
#include <QImage>
#include <QMenu>
#include <QPainter>
#include <QScreen>
#include <QSettings>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QWindow>
#include <QtTest>

class TstOverlay : public QObject
{
    Q_OBJECT
private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test"));
    }

    void watchedWindowGone()
    {
        WindowWatch watch;
        QSignalSpy changed(&watch, &WindowWatch::windowChanged);
        {
            QQuickWindow window;
            watch.setWindow(&window);
        }
        QVERIFY(!watch.window());
        QCOMPARE(changed.size(), 2);
        QVERIFY(!watch.exposed());
        QCOMPARE(watch.ratio(), 1.0);
    }

    void settingsClampAndPersist()
    {
        {
            OverlayController o(nullptr);
            o.setScale(10);
            QCOMPARE(o.scale(), 3.0);
            o.setScale(0.01);
            QCOMPARE(o.scale(), 0.4);
            o.setScale(1.25);
            o.setPlayerOpacity(0);
            QCOMPARE(o.playerOpacity(), 0.15);
            o.setPlayerOpacity(0.8);
            o.setLocked(true);
            o.setHideWhenIdle(true);
        }
        OverlayController again(nullptr);
        QCOMPARE(again.scale(), 1.25);
        QCOMPARE(again.playerOpacity(), 0.8);
        QVERIFY(again.locked());
        QVERIFY(again.hideWhenIdle());
        again.setLocked(false);
        again.setHideWhenIdle(false);
        again.setScale(1);
        again.setPlayerOpacity(1);
    }

#ifdef Q_OS_WIN
    void failedShortcutKeepsPrevious()
    {
        const QKeySequence first("Ctrl+Alt+Shift+F19");
        GlobalShortcut key("test", {}, first, nullptr);
        if (key.sequence() != first)
            QSKIP("Windows gives no global shortcuts to this session");
        QVERIFY(!key.setSequence(QKeySequence(Qt::CTRL | Qt::Key_MediaPlay)));
        QCOMPARE(key.sequence(), first);
        QVERIFY(key.setSequence({}));
        QSettings().remove("shortcuts/test");
    }
#endif

    // Keys someone else holds right now don't work, and can be given up for good all the same.
    void shortcutSwitchedOffStaysOff()
    {
        QSettings s;
        s.setValue("shortcuts/test", "Ctrl+Alt+Shift+F19");
        GlobalShortcut key("test", {}, QKeySequence("Ctrl+Alt+Shift+F20"), nullptr);
        QVERIFY(key.setSequence({}));
        QVERIFY(s.contains("shortcuts/test"));
        QCOMPARE(s.value("shortcuts/test").toString(), QString());
        QVERIFY(GlobalShortcut("test", {}, QKeySequence("Ctrl+Alt+Shift+F20"), nullptr).sequence().isEmpty());
        s.remove("shortcuts/test");
    }

    void autostartBelongsToThisInstall()
    {
        const QString exe = "C:/My Apps/necos-miniplayer.exe";
        QVERIFY(OverlayController::startsProgram("\"c:\\My Apps\\Necos-Miniplayer.exe\"", exe));
        QVERIFY(OverlayController::startsProgram("\"C:\\My Apps\\necos-miniplayer.exe\" --tray", exe));
        QVERIFY(OverlayController::startsProgram(exe, exe));
        QVERIFY(!OverlayController::startsProgram("\"C:/My Apps/other.exe\" \"C:/My Apps/necos-miniplayer.exe\"", exe));
        QVERIFY(!OverlayController::startsProgram("C:/Old/necos-miniplayer.exe", exe));
        QVERIFY(!OverlayController::startsProgram(exe + ".bak", exe));
        QVERIFY(!OverlayController::startsProgram({}, exe));
    }

    void positionSurvivesImmediateQuit()
    {
        QSettings s;
        s.setValue("overlay/pos", QPoint(5, 5));
        QPoint corner;
        {
            OverlayController o(nullptr);
            o.resetPosition();
            corner = o.position();
        }
        const auto saved = s.value("overlay/pos").toPoint();
        s.remove("overlay/pos");
        s.remove("overlay/screen");
        QCOMPARE(saved, corner);
    }

    void restoredPositionFitsTheScreen()
    {
        QSettings s;
        s.setValue("overlay/screen", "unplugged");
        s.setValue("overlay/pos", QPoint(9000, 5000));
        OverlayController o(nullptr);
        s.remove("overlay/screen");
        s.remove("overlay/pos");
        QWindow w;
        w.resize(280, 100);
        o.attach(&w);
        const QRect screen = QGuiApplication::primaryScreen()->geometry();
        QCOMPARE(w.geometry().bottomRight(), screen.bottomRight());
        w.resize(screen.size() * 2);
        QCOMPARE(w.position(), screen.topLeft());
        o.resetPosition();
        QCOMPARE(w.position(), screen.topLeft());
    }

    void autostartFollowsTheAppImage()
    {
#ifdef Q_OS_WIN
        QSKIP("desktop files");
#endif
        const QString path = OverlayController::autostartPath();
        QVERIFY(path.contains("qttest"));
        QDir().mkpath(QFileInfo(path).path());
        QTemporaryDir dir;
        const QString image = dir.filePath(QStringLiteral("Neco's $new 100%.AppImage"));
        QVERIFY(QFile(image).open(QIODevice::WriteOnly));
        auto write = [&path](const QString &program) {
            QFile f(path);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write(QStringLiteral("[Desktop Entry]\nExec=%1 --toggle\nX-Mine=1\n").arg(OverlayController::desktopExecArgument(program)).toUtf8());
        };
        auto read = [&path] {
            QFile f(path);
            return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
        };
        qputenv("APPIMAGE", image.toUtf8());
        // An old mount, and a renamed AppImage: both point at the file that exists.
        for (const auto &gone : {QStringLiteral("/tmp/.mount_NecoXY/usr/bin/necos-miniplayer"), dir.filePath(QStringLiteral("a \"b\" \\ old.AppImage"))}) {
            write(gone);
            OverlayController::repairAutostart();
            QCOMPARE(read(), QStringLiteral("[Desktop Entry]\nExec=%1 --toggle\nX-Mine=1\n").arg(OverlayController::desktopExecArgument(image)));
        }
        // One of an older version opened no window without being told; what else it says stays.
        write(image);
        OverlayController::repairAutostart();
        QCOMPARE(read(), QStringLiteral("[Desktop Entry]\nExec=%1 --toggle\nX-Mine=1\n").arg(OverlayController::desktopExecArgument(image)));
        {
            QFile f(path);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write(QStringLiteral("[Desktop Entry]\nExec=%1\nX-Mine=1\n").arg(OverlayController::desktopExecArgument(image)).toUtf8());
        }
        OverlayController::repairAutostart();
        QCOMPARE(read(), QStringLiteral("[Desktop Entry]\nExec=%1 --tray\nX-Mine=1\n").arg(OverlayController::desktopExecArgument(image)));
        // One that is still there is the person's choice.
        const QString kept = read();
        qputenv("APPIMAGE", "/somewhere/else.AppImage");
        OverlayController::repairAutostart();
        QCOMPARE(read(), kept);
        // Another AppImage's variables, inherited: not ours.
        qputenv("APPDIR", "/tmp/.mount_Terminal");
        QVERIFY(AppInfo::appImage().isEmpty());
        QCOMPARE(AppInfo::programPath(), QCoreApplication::applicationFilePath());
        qunsetenv("APPDIR");
        qunsetenv("APPIMAGE");
        QFile::remove(path);
    }

    void autostartFile()
    {
#ifdef Q_OS_WIN
        QSKIP("the registry: the real one of whoever runs this");
#endif
        OverlayController o(nullptr);
        QVERIFY(OverlayController::autostartPath().contains("qttest")); // tests never touch the real autostart
        o.setAutostart(true);
        QVERIFY(o.autostart());
        QFile f(OverlayController::autostartPath());
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QByteArray content = f.readAll();
        f.close();
        QVERIFY(content.contains("Exec="));
        QVERIFY(content.contains("Neco's Miniplayer"));
        o.setAutostart(false);
        QVERIFY(!o.autostart());

#ifndef Q_OS_WIN
        // Any path survives the Exec line (spaces, quotes, $, backticks, backslashes, %)...
        QCOMPARE(OverlayController::desktopExecArgument(QStringLiteral("/opt/my apps/a\"b$c`d\\e%f")),
                 QStringLiteral("\"/opt/my apps/a\\\\\"b\\\\$c\\\\`d\\\\\\\\e%%f\""));
        // ...and an AppImage starts itself, not its temporary mount.
        qputenv("APPIMAGE", "/home/me/Apps/Neco's Miniplayer.AppImage");
        o.setAutostart(true);
        qunsetenv("APPIMAGE");
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QByteArray appImage = f.readAll();
        f.close();
        QVERIFY2(appImage.contains("\nExec=\"/home/me/Apps/Neco's Miniplayer.AppImage\" --tray\n"), appImage.constData());
        o.setAutostart(false);
#endif
    }

    void blurRegionFollowsShape()
    {
        QImage mask(100, 50, QImage::Format_ARGB32_Premultiplied);
        mask.fill(Qt::transparent);
        QPainter p(&mask);
        p.setBrush(Qt::white);
        p.setPen(Qt::NoPen);
        p.drawEllipse(QRect(0, 0, 100, 50));
        p.end();
        const QRegion r = OverlayController::regionFromMask(mask, QPoint(10, 20), 2.0);
        QVERIFY(!r.isEmpty());
        const QRect b = r.boundingRect();
        QVERIFY(qAbs(b.left() - 10) <= 2);
        QVERIFY(qAbs(b.top() - 20) <= 2);
        QVERIFY(qAbs(b.width() - 200) <= 3);
        QVERIFY(qAbs(b.height() - 100) <= 3);
        QVERIFY(!r.contains(QPoint(12, 22)));   // corner, outside the ellipse
        QVERIFY(r.contains(QPoint(110, 70)));   // center
        QVERIFY(OverlayController::regionFromMask(QImage(), {}, 1).isEmpty());
    }

    void snapsToScreenEdges()
    {
        const QRect screen(1164, 0, 1920, 1080); // a second monitor, right of the first one
        const QSize size(380, 150);
        // Close to the left edge: sticks to it, keeping the margin.
        QCOMPARE(OverlayController::snapToEdges(QRect(QPoint(1164 + 20, 300), size), screen, 18, 12), QPoint(1164 + 12, 300));
        // Close to the bottom-right corner: sticks to both edges.
        const QPoint corner(1164 + 1920 - 12 - 380, 1080 - 12 - 150);
        QCOMPARE(OverlayController::snapToEdges(QRect(corner + QPoint(-9, 7), size), screen, 18, 12), corner);
        // In the middle: left alone.
        QCOMPARE(OverlayController::snapToEdges(QRect(QPoint(1800, 400), size), screen, 18, 12), QPoint(1800, 400));
    }

    void staysInsideItsScreen()
    {
        const QRect screen(0, 149, 1164, 931); // the scaled left monitor
        const QSize size(380, 150);
        QCOMPARE(OverlayController::clampInto(QRect(QPoint(-50, 100), size), screen), QPoint(0, 149));
        QCOMPARE(OverlayController::clampInto(QRect(QPoint(1000, 1000), size), screen), QPoint(1164 - 380, 149 + 931 - 150));
        QCOMPARE(OverlayController::clampInto(QRect(QPoint(300, 400), size), screen), QPoint(300, 400));
        // Bigger than the screen: pinned to the top-left instead of going negative.
        QCOMPARE(OverlayController::clampInto(QRect(QPoint(50, 200), QSize(2000, 2000)), screen), QPoint(0, 149));
    }

    void hidingOptionsPersist()
    {
        {
            OverlayController o(nullptr);
            QCOMPARE(o.chromeMode(), QStringLiteral("auto")); // the player decides: double click by default
            QVERIFY(o.onlyWithMusic());                       // out of sight when nothing plays
            QVERIFY(!o.aboveFullscreen());                    // fullscreen games cover the player by default
            o.setChromeMode(QStringLiteral("hover"));
            o.setChromeMode(QStringLiteral("nonsense"));      // ignored
            o.setOnlyWithMusic(false);
            o.setAboveFullscreen(true);
            o.setFreezeWhenPaused(false);
            o.setPlayerSize(QStringLiteral("builtin:card"), 420, 190);
        }
        OverlayController again(nullptr);
        QCOMPARE(again.chromeMode(), QStringLiteral("hover"));
        QVERIFY(!again.onlyWithMusic());
        QVERIFY(again.aboveFullscreen());
        QVERIFY(!again.freezeWhenPaused());
        QCOMPARE(again.playerSize(QStringLiteral("builtin:card")), QSizeF(420, 190));
        QVERIFY(!again.playerSize(QStringLiteral("builtin:never-resized")).isValid());
        again.setChromeMode(QStringLiteral("auto"));
        again.setOnlyWithMusic(true);
        again.setAboveFullscreen(false);
        again.setFreezeWhenPaused(true);
    }

    // Runs with a virtual two-monitor layout (the "overlay-two-monitors" test): left monitor
    // 1164×931 at (0,149), right monitor 1920×1080 at (1164,0), like a real mixed setup.
    void dragAcrossMonitors()
    {
        if (QGuiApplication::screens().size() < 2)
            QSKIP("needs the two-monitor offscreen layout");
        OverlayController o(nullptr);
        QWindow w;
        w.resize(380, 150);
        o.attach(&w);
        o.setScreenName(QStringLiteral("HDMI-A-1"));
        w.show();
        QCOMPARE(w.screen()->name(), QStringLiteral("HDMI-A-1"));
        QSignalSpy named(&o, &OverlayController::screenNameChanged); // (the settings show where it is)

        // Grab the player in the middle and drag it with the mouse onto the right monitor.
        const QPoint grab(190, 75);
        QCursor::setPos(w.position() + grab);
        o.beginDrag(grab.x(), grab.y());
        QVERIFY(o.dragging());
        for (int x = w.position().x() + grab.x(); x < 1164 + 700; x += 40) {
            QCursor::setPos(QPoint(x, 420));
            o.updateDrag(0, 0);
        }
        QCursor::setPos(QPoint(1164 + 700, 420));
        o.endDrag(0, 0);
        QVERIFY(!o.dragging());
        QCOMPARE(o.screenName(), QStringLiteral("DP-1"));
        QCOMPARE(named.count(), 1);
        QCOMPARE(w.screen()->name(), QStringLiteral("DP-1"));
        QCOMPARE(o.position(), QPoint(700 - grab.x(), 420 - grab.y())); // relative to DP-1

        // Dropped near the right monitor's top-right corner: snaps to it (12 px margin).
        QCursor::setPos(w.position() + grab);
        o.beginDrag(grab.x(), grab.y());
        QCursor::setPos(QPoint(1164 + 1920 - 380 + grab.x() - 20, 20 + grab.y()));
        o.endDrag(0, 0);
        QCOMPARE(o.position(), QPoint(1920 - 12 - 380, 12));

        // And back to the left monitor, dropped half outside of it: pulled fully inside.
        QCursor::setPos(w.position() + grab);
        o.beginDrag(grab.x(), grab.y());
        QCursor::setPos(QPoint(-100 + grab.x(), 1000 + grab.y()));
        o.endDrag(0, 0);
        QCOMPARE(o.screenName(), QStringLiteral("HDMI-A-1"));
        QCOMPARE(o.position(), QPoint(0, 931 - 150));

        const auto leftScale = w.screen()->devicePixelRatio();
        o.setScreenName("DP-1");
        QVERIFY(w.screen()->devicePixelRatio() != leftScale);
        w.resize(1600, 1000);
        o.setScreenName("HDMI-A-1");
        QCOMPARE(w.position(), QPoint(0, 149));
        QCOMPARE(o.position(), QPoint(0, 0));

        // Locked: no dragging at all.
        o.setLocked(true);
        o.beginDrag(grab.x(), grab.y());
        QVERIFY(!o.dragging());
        o.setLocked(false);
    }

    // The keyboard or a window manager can move it too: the settings show where it went.
    void movedByTheSystem()
    {
        if (QGuiApplication::screens().size() < 2)
            QSKIP("needs the two-monitor offscreen layout");
        OverlayController o(nullptr);
        QWindow w;
        w.resize(380, 150);
        o.attach(&w);
        o.setScreenName(QStringLiteral("HDMI-A-1"));
        w.show();
        QTest::qWait(50);
        QSignalSpy named(&o, &OverlayController::screenNameChanged);
        w.setPosition(1164 + 300, 200);
        QTRY_COMPARE(o.screenName(), QStringLiteral("DP-1"));
        QCOMPARE(named.count(), 1);
        QCOMPARE(o.position(), QPoint(300, 200));
    }

    void toggleShowsAndHides()
    {
        OverlayController o(nullptr);
        QSignalSpy spy(&o, &OverlayController::shownChanged);
        const bool before = o.shown();
        o.toggleShown();
        QCOMPARE(o.shown(), !before);
        o.toggleShown();
        QCOMPARE(o.shown(), before);
        QCOMPARE(spy.count(), 2);
    }

    // With no music the player is out of sight though "shown": the first click on the tray brings it
    // out instead of hiding what nobody sees.
    void toggleBringsOutWhatNobodySees()
    {
        OverlayController o(nullptr);
        QWindow w;
        w.resize(200, 80);
        o.attach(&w);
        QSignalSpy hidden(&o, &OverlayController::shownChanged), asked(&o, &OverlayController::attentionRequested);
        QVERIFY(o.shown() && !w.isVisible());
        o.toggleShown();
        QCOMPARE(asked.count(), 1);
        QVERIFY(o.shown() && hidden.isEmpty());
        w.show();
        o.toggleShown();
        QVERIFY(!o.shown());
        QCOMPARE(asked.count(), 1);
        w.hide();
        o.toggleShown();
        QVERIFY(o.shown());
        QCOMPARE(asked.count(), 1);
    }

    // Prepared after its window was made, the menu could change what the window is (see-through):
    // X11 then refused its picture in the window of the second time, and it came up blank.
    void menuIsPreparedBeforeItsWindow()
    {
        struct Watch : QObject {
            int prepared = 0, late = 0;
            bool eventFilter(QObject *o, QEvent *e) override
            {
                if (auto *menu = qobject_cast<QMenu *>(o); menu && e->type() == QEvent::Polish) {
                    ++prepared;
                    late += menu->testAttribute(Qt::WA_WState_Created);
                }
                return false;
            }
        } watch;
        OverlayController o(nullptr);
        QWindow w;
        o.attach(&w);
        w.show();
        qApp->installEventFilter(&watch);
        for (int time = 0; time < 2; ++time) {
            o.showMenu(5, 5);
            auto *menu = QApplication::activePopupWidget();
            QVERIFY(menu);
            QCOMPARE(menu->windowHandle()->transientParent(), &w);
            menu->close();
        }
        QVERIFY(watch.prepared > 0);
        QCOMPARE(watch.late, 0);
    }

    // The menu is readable whatever the desktop's own style would make of it: the app's letters on
    // the app's panel, in the menus inside it as well.
    void menuHasTheAppsColors()
    {
        const QPalette before = QApplication::palette();
        QPalette p = before;
        p.setColor(QPalette::Button, QColor(20, 30, 40));
        p.setColor(QPalette::WindowText, QColor(250, 240, 230));
        p.setColor(QPalette::Accent, QColor(255, 120, 0));
        QApplication::setPalette(p);
        OverlayController o(nullptr);
        const QImage image = o.menuPicture().toImage();
        QCOMPARE(image.pixelColor(image.width() - 8, image.height() - 8), QColor(20, 30, 40));
        int letters = 0, pointed = 0;
        for (int y = 0; y < image.height(); ++y) {
            for (int x = 0; x < image.width(); ++x) {
                const QColor c = image.pixelColor(x, y);
                letters += c.red() > 180 && c.green() > 170 && c.blue() > 160;
                pointed += c.red() > 180 && c.green() < 150 && c.blue() < 80;
            }
        }
        QVERIFY2(letters > 200, qPrintable(QString::number(letters)));
        QVERIFY2(pointed > 20, qPrintable(QString::number(pointed)));
        QWindow w;
        o.attach(&w);
        w.show();
        o.showMenu(5, 5);
        auto *menu = QApplication::activePopupWidget();
        QVERIFY(menu);
        const auto inside = menu->findChildren<QMenu *>();
        QVERIFY(inside.size() > 3);
        for (const auto *m : inside)
            QCOMPARE(m->style(), menu->style());
        menu->close();
        QApplication::setPalette(before);
    }
};

QTEST_MAIN(TstOverlay)
#include "tst_overlay.moc"
