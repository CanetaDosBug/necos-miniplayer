// A color taken from the screen: by clicking on a frozen picture of it (Windows, X11), and through
// the desktop's own picker (Linux), with a stand-in for that one on the test's private D-Bus.
#include <QGuiApplication>
#include <QPainter>
#include <QPointer>
#include <QRasterWindow>
#include <QScreen>
#include <QSignalSpy>
#include <QTest>

#include "../src/core/screencolor.h"

#ifdef HAVE_DBUS
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusContext>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>

struct Rgb
{
    double r = 0, g = 0, b = 0;
};
Q_DECLARE_METATYPE(Rgb)
QDBusArgument &operator<<(QDBusArgument &a, const Rgb &c)
{
    a.beginStructure();
    a << c.r << c.g << c.b;
    a.endStructure();
    return a;
}
const QDBusArgument &operator>>(const QDBusArgument &a, Rgb &c)
{
    a.beginStructure();
    a >> c.r >> c.g >> c.b;
    a.endStructure();
    return a;
}

class Portal : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.portal.Screenshot")
    Q_PROPERTY(uint version MEMBER version)
public:
    uint version = 2;
    uint code = 0; // 0 = taken, 1 = the person changed their mind
    bool refuses = false;
public slots:
    QDBusObjectPath PickColor(const QString &, const QVariantMap &options)
    {
        if (refuses) {
            sendErrorReply(QDBusError::AccessDenied, QStringLiteral("no"));
            return {};
        }
        const QString path = QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2")
                                 .arg(message().service().mid(1).replace(u'.', u'_'), options.value(QStringLiteral("handle_token")).toString());
        QDBusMessage said = QDBusMessage::createSignal(path, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"));
        said << code << (code ? QVariantMap() : QVariantMap{{QStringLiteral("color"), QVariant::fromValue(Rgb{1.0, 0.2, 0.0})}});
        connection().send(said);
        return QDBusObjectPath(path);
    }
};
#endif

class Painted : public QRasterWindow // (all over the screen)
{
public:
    Painted()
    {
        setFlags(Qt::FramelessWindowHint);
        setGeometry(QGuiApplication::primaryScreen()->geometry());
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter p(this);
        p.fillRect(QRect(QPoint(), size()), QColor(0x12, 0x34, 0x56));
        p.fillRect(100, 100, 1, 1, QColor(0xff, 0x80, 0x00));
    }
};

class TstScreenColor : public QObject
{
    Q_OBJECT
private:
    static QWindow *pane()
    {
        for (QWindow *w : QGuiApplication::topLevelWindows())
            if (w->objectName() == QLatin1String("ScreenPane"))
                return w;
        return nullptr;
    }

private slots:
    void fromAFrozenScreen()
    {
        Painted there;
        there.show();
        QVERIFY(QTest::qWaitForWindowExposed(&there));
        ScreenColor screen;
        QVERIFY(screen.available());
        QSignalSpy picked(&screen, &ScreenColor::picked), ended(&screen, &ScreenColor::ended);

        screen.pick();
        QVERIFY(pane());
        QVERIFY(QTest::qWaitForWindowExposed(pane()));
        QCOMPARE(pane()->geometry(), there.geometry());
        screen.pick(); // (once more meanwhile: nothing new)
        QTest::mouseRelease(pane(), Qt::LeftButton, {}, {100, 100}); // (of a click that began elsewhere)
        QTest::mouseMove(pane(), {90, 90});
        QTest::mousePress(pane(), Qt::LeftButton, {}, {90, 90});
        QTest::qWait(50);
        QVERIFY(pane()); // (the windows behind never see half a click)
        QCOMPARE(picked.count() + ended.count(), 0);
        QTest::mouseRelease(pane(), Qt::LeftButton, {}, {100, 100});
        QTRY_COMPARE(picked.count(), 1);
        QCOMPARE(picked.takeFirst().first().value<QColor>().name(), QStringLiteral("#ff8000"));
        QVERIFY(!pane());

        // Esc, or the other button: nothing was taken, and nothing is left on the screen.
        for (const bool byKey : {true, false}) {
            screen.pick();
            QVERIFY(QTest::qWaitForWindowExposed(pane()));
            if (byKey)
                QTest::keyClick(pane(), Qt::Key_Escape);
            else
                QTest::mouseClick(pane(), Qt::RightButton, {}, {100, 100});
            QTRY_COMPARE(ended.count(), byKey ? 1 : 2);
            QVERIFY(!pane());
        }
        QCOMPARE(picked.count(), 0);
    }

    // The window it was asked from is gone: so are the panes.
    void nothingStaysBehind()
    {
        Painted there;
        there.show();
        QVERIFY(QTest::qWaitForWindowExposed(&there));
        {
            ScreenColor screen;
            screen.pick();
            QVERIFY(pane());
        }
        QVERIFY(!pane());
    }

#ifdef HAVE_DBUS
    void throughTheDesktop()
    {
        qDBusRegisterMetaType<Rgb>();
        QDBusConnection desktop = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("desktop"));
        Portal portal;
        QVERIFY(desktop.registerObject(QStringLiteral("/org/freedesktop/portal/desktop"), &portal, QDBusConnection::ExportAllSlots | QDBusConnection::ExportAllProperties));
        if (!desktop.registerService(QStringLiteral("org.freedesktop.portal.Desktop")))
            QSKIP("this session has a desktop portal of its own");

        ScreenColor screen;
        QSignalSpy told(&screen, &ScreenColor::availableChanged), picked(&screen, &ScreenColor::picked), ended(&screen, &ScreenColor::ended);
        QTRY_COMPARE(told.count(), 1);
        screen.pick();
        QVERIFY(!pane());
        QTRY_COMPARE(picked.count(), 1);
        QCOMPARE(picked.first().first().value<QColor>().name(), QStringLiteral("#ff3300"));
        portal.code = 1;
        screen.pick();
        QTRY_COMPARE(ended.count(), 1);
        portal.refuses = true;
        screen.pick();
        QTRY_COMPARE(ended.count(), 2);
        portal.refuses = false;
        portal.code = 0;
        screen.pick();
        QTRY_COMPARE(picked.count(), 2);

        // A desktop whose portal is older, from before it could do this.
        portal.version = 1;
        ScreenColor old;
        QSignalSpy oldTold(&old, &ScreenColor::availableChanged);
        QTest::qWait(200);
        QCOMPARE(oldTold.count(), 0);
        desktop.unregisterService(QStringLiteral("org.freedesktop.portal.Desktop"));
    }
#endif
};

QTEST_MAIN(TstScreenColor)
#include "tst_screencolor.moc"
