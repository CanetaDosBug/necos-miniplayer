#include "screencolor.h"

#include <QCursor>
#include <QGuiApplication>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QPaintEvent>
#include <QPainter>
#include <QRasterWindow>
#include <QScreen>
#include <functional>
#include <utility>
#ifdef HAVE_DBUS
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QRandomGenerator>
#endif

// One screen as it was a moment ago, to click on.
class ScreenPane : public QRasterWindow
{
public:
    ScreenPane(QScreen *screen, const QImage &picture, std::function<void(const QColor &)> done)
        : m_picture(picture)
        , m_ratio(picture.devicePixelRatio())
        , m_done(std::move(done))
    {
        m_picture.setDevicePixelRatio(1);
        setObjectName(QStringLiteral("ScreenPane"));
        setFlags(Qt::FramelessWindowHint | Qt::Tool | Qt::WindowStaysOnTopHint | Qt::NoDropShadowWindowHint);
        setScreen(screen);
        setGeometry(screen->geometry());
        setCursor(Qt::CrossCursor);
        m_at = QCursor::pos(screen) - screen->geometry().topLeft();
    }

protected:
    void paintEvent(QPaintEvent *event) override
    {
        QPainter p(this);
        p.setClipRegion(event->region());
        p.drawImage(QRectF(QPointF(), QSizeF(m_picture.size()) / m_ratio), m_picture);
        if (!QRect(QPoint(), size()).contains(m_at))
            return;
        const QRect box = loupe();
        const QPoint c = pixel();
        p.fillRect(box, QColor(0x25, 0x24, 0x22));
        const QRect view = box.adjusted(1, 1, -1, -kLabel);
        p.setClipRect(view);
        for (int y = 0; y < kSide; ++y) {
            for (int x = 0; x < kSide; ++x) {
                const QPoint at = c + QPoint(x - kSide / 2, y - kSide / 2);
                if (m_picture.valid(at))
                    p.fillRect(QRect(view.topLeft() + QPoint(x, y) * kZoom, QSize(kZoom, kZoom)), m_picture.pixelColor(at));
            }
        }
        p.setClipping(false);
        const QRect middle(view.topLeft() + QPoint(kSide / 2, kSide / 2) * kZoom, QSize(kZoom, kZoom));
        p.setPen(Qt::black);
        p.drawRect(middle.adjusted(-2, -2, 1, 1));
        p.setPen(Qt::white);
        p.drawRect(middle.adjusted(-1, -1, 0, 0));
        p.drawText(QRect(box.left(), box.bottom() - kLabel + 1, box.width(), kLabel), Qt::AlignCenter, m_picture.pixelColor(c).name());
        p.setPen(QColor(255, 255, 255, 0x60));
        p.drawRect(box.adjusted(0, 0, -1, -1));
    }
    void mouseMoveEvent(QMouseEvent *e) override { look(e->position().toPoint()); }
    void mousePressEvent(QMouseEvent *e) override
    {
        m_pressed = true;
        look(e->position().toPoint());
    }
    // (Not as it is pressed: the window behind would get the release, and Windows opens menus with it.)
    void mouseReleaseEvent(QMouseEvent *e) override
    {
        if (!std::exchange(m_pressed, false))
            return;
        m_at = e->position().toPoint();
        m_done(e->button() == Qt::LeftButton ? m_picture.pixelColor(pixel()) : QColor());
    }
    void keyPressEvent(QKeyEvent *e) override
    {
        if (e->key() == Qt::Key_Escape)
            m_done(QColor());
    }
    bool event(QEvent *e) override
    {
        if (e->type() == QEvent::Leave) // on to another screen
            look(QPoint(-1, -1));
        return QRasterWindow::event(e);
    }

private:
    static constexpr int kSide = 13, kZoom = 9, kLabel = 24; // pixels seen, how large each, the code's line
    QPoint pixel() const
    {
        const QPointF at = QPointF(m_at) * m_ratio;
        return {qBound(0, int(at.x()), m_picture.width() - 1), qBound(0, int(at.y()), m_picture.height() - 1)};
    }
    QRect loupe() const // beside the mouse, on the side with room
    {
        const QSize s(kSide * kZoom + 2, kSide * kZoom + 1 + kLabel);
        return {QPoint(m_at.x() + 20 + s.width() < width() ? m_at.x() + 20 : m_at.x() - 20 - s.width(),
                       m_at.y() + 20 + s.height() < height() ? m_at.y() + 20 : m_at.y() - 20 - s.height()), s};
    }
    void look(const QPoint &at)
    {
        const QMargins around(2, 2, 2, 2); // (between two pixels at 125% and the like, its edge would stay behind)
        const QRect before = loupe() + around;
        m_at = at;
        update(QRegion(before) + (loupe() + around));
    }
    QImage m_picture;
    qreal m_ratio;
    std::function<void(const QColor &)> m_done;
    QPoint m_at;
    bool m_pressed = false;
};

#ifdef HAVE_DBUS
namespace {
const QString kPortal = QStringLiteral("org.freedesktop.portal.Desktop");
const QString kPortalPath = QStringLiteral("/org/freedesktop/portal/desktop");
const QString kScreenshot = QStringLiteral("org.freedesktop.portal.Screenshot");
const QString kRequest = QStringLiteral("org.freedesktop.portal.Request");
}
#endif

ScreenColor::ScreenColor(QObject *parent)
    : QObject(parent)
{
    // (X11 inside a Wayland session sees its own windows only: a picture of it is mostly black.)
    const QString platform = QGuiApplication::platformName();
    m_freezes = platform == QLatin1String("windows") || platform == QLatin1String("offscreen")
        || (platform == QLatin1String("xcb") && !qEnvironmentVariableIsSet("WAYLAND_DISPLAY"));
#ifdef HAVE_DBUS
    QDBusMessage ask = QDBusMessage::createMethodCall(kPortal, kPortalPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    ask << kScreenshot << QStringLiteral("version");
    ask.setAutoStartService(false); // (a desktop that has it has it running: Qt itself asks for it)
    auto *answer = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(ask), this);
    connect(answer, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        const QDBusPendingReply<QDBusVariant> version = *w;
        if (version.isError() || version.value().variant().toUInt() < 2) // (colors came with 2)
            return;
        m_portal = true;
        emit availableChanged();
    });
#endif
}

ScreenColor::~ScreenColor() = default;

void ScreenColor::pick()
{
    if (m_busy || !available())
        return;
    m_busy = true;
#ifdef HAVE_DBUS
    if (m_portal) {
        // Where the answer will come from is known beforehand: listen first, then ask.
        QDBusConnection bus = QDBusConnection::sessionBus();
        const QString token = QStringLiteral("necos%1").arg(QRandomGenerator::global()->generate());
        m_request = QStringLiteral("%1/request/%2/%3").arg(kPortalPath, bus.baseService().mid(1).replace(u'.', u'_'), token);
        bus.connect(kPortal, m_request, kRequest, QStringLiteral("Response"), this, SLOT(answered(uint,QVariantMap)));
        QDBusMessage ask = QDBusMessage::createMethodCall(kPortal, kPortalPath, kScreenshot, QStringLiteral("PickColor"));
        ask << QString() << QVariantMap{{QStringLiteral("handle_token"), token}};
        auto *sent = new QDBusPendingCallWatcher(bus.asyncCall(ask), this);
        connect(sent, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
            w->deleteLater();
            if (w->isError())
                answered(2, {});
        });
        return;
    }
#endif
    freeze();
}

void ScreenColor::answered(uint code, const QVariantMap &results)
{
#ifdef HAVE_DBUS
    QDBusConnection::sessionBus().disconnect(kPortal, m_request, kRequest, QStringLiteral("Response"), this, SLOT(answered(uint,QVariantMap)));
    QColor color;
    const QVariant given = results.value(QStringLiteral("color"));
    if (code == 0 && given.userType() == qMetaTypeId<QDBusArgument>()) {
        const auto rgb = given.value<QDBusArgument>(); // (three numbers from 0 to 1)
        double r = 0, g = 0, b = 0;
        rgb.beginStructure();
        rgb >> r >> g >> b;
        rgb.endStructure();
        color = QColor::fromRgbF(float(qBound(0.0, r, 1.0)), float(qBound(0.0, g, 1.0)), float(qBound(0.0, b, 1.0)));
    }
    finish(color);
#else
    Q_UNUSED(code)
    Q_UNUSED(results)
#endif
}

void ScreenColor::freeze()
{
    m_back = QGuiApplication::focusWindow();
    const auto done = [this](const QColor &color) {
        // (after the click that ends it was dealt with by the pane it is about to delete)
        QMetaObject::invokeMethod(this, [this, color] { finish(color); }, Qt::QueuedConnection);
    };
    const QList<QScreen *> screens = QGuiApplication::screens();
    for (QScreen *screen : screens) { // all the pictures first: none has another's pane in it
        const QImage picture = screen->grabWindow().toImage();
        if (!picture.isNull())
            m_panes.push_back(std::make_unique<ScreenPane>(screen, picture, done));
    }
    for (const auto &pane : m_panes) {
        pane->show();
        if (pane->geometry().contains(QCursor::pos()))
            pane->requestActivate(); // (for Esc)
    }
    if (m_panes.empty())
        finish(QColor());
}

void ScreenColor::finish(const QColor &color)
{
    if (!m_busy)
        return;
    m_busy = false;
    if (!m_panes.empty()) {
        m_panes.clear();
        if (m_back)
            m_back->requestActivate();
    }
    if (color.isValid())
        emit picked(color);
    else
        emit ended();
}
