#include "menustyle.h"

#include <QApplication>
#include <QMenu>
#include <QPainter>
#include <QStyleOption>

namespace {
constexpr int kRow = 30, kLine = 9; // heights: an entry, a dividing line
constexpr int kLeft = 32, kRight = 32; // beside the words: the check, the arrow of a menu inside
constexpr int kAround = 4;

QColor faint(const QPalette &palette, qreal alpha)
{
    QColor c = palette.color(QPalette::Active, QPalette::WindowText);
    c.setAlphaF(alpha);
    return c;
}
} // namespace

MenuStyle::MenuStyle(QObject *parent)
    : QProxyStyle(QStringLiteral("fusion"))
{
    setParent(parent);
}

void MenuStyle::dress(QMenu *menu)
{
    QFont font = QApplication::font();
    font.setPixelSize(13);
    QList<QMenu *> all = menu->findChildren<QMenu *>();
    all.prepend(menu);
    for (QMenu *m : std::as_const(all)) {
        m->setStyle(this);
        m->setPalette(QApplication::palette());
        m->setFont(font);
    }
}

int MenuStyle::pixelMetric(PixelMetric metric, const QStyleOption *option, const QWidget *widget) const
{
    switch (metric) {
    case PM_MenuPanelWidth:
        return 1;
    case PM_MenuHMargin:
    case PM_MenuVMargin:
        return kAround;
    default:
        return QProxyStyle::pixelMetric(metric, option, widget);
    }
}

QSize MenuStyle::sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &contents, const QWidget *widget) const
{
    const auto *item = qstyleoption_cast<const QStyleOptionMenuItem *>(option);
    if (type != CT_MenuItem || !item)
        return QProxyStyle::sizeFromContents(type, option, contents, widget);
    if (item->menuItemType == QStyleOptionMenuItem::Separator)
        return {contents.width(), kLine};
    return {kLeft + contents.width() + kRight, qMax(kRow, contents.height() + 8)};
}

void MenuStyle::drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const
{
    if (element == PE_FrameMenu)
        return; // drawn with the panel
    if (element != PE_PanelMenu) {
        QProxyStyle::drawPrimitive(element, option, painter, widget);
        return;
    }
    painter->save();
    painter->fillRect(option->rect, option->palette.button());
    painter->setPen(faint(option->palette, 0.22));
    painter->drawRect(option->rect.adjusted(0, 0, -1, -1));
    painter->restore();
}

void MenuStyle::drawControl(ControlElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const
{
    if (element == CE_MenuEmptyArea)
        return; // (the panel shows)
    const auto *item = qstyleoption_cast<const QStyleOptionMenuItem *>(option);
    if (element != CE_MenuItem || !item) {
        QProxyStyle::drawControl(element, option, painter, widget);
        return;
    }
    const QRect r = item->rect;
    const QPalette &palette = item->palette;
    if (item->menuItemType == QStyleOptionMenuItem::Separator) {
        painter->fillRect(QRect(r.x(), r.y() + r.height() / 2, r.width(), 1), faint(palette, 0.13));
        return;
    }
    const auto at = [&](int x, int width) { return QRectF(visualRect(item->direction, r, QRect(r.x() + x, r.y(), width, r.height()))); };
    const auto stroke = [&](const QColor &color, const QPolygonF &line) {
        painter->setPen(QPen(color, 1.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        painter->setBrush(Qt::NoBrush);
        painter->drawPolyline(line);
    };
    const bool on = item->state & State_Enabled, pointed = on && (item->state & State_Selected);
    const QColor accent = palette.color(QPalette::Active, QPalette::Accent);
    const QColor ink = pointed ? accent : palette.color(on ? QPalette::Active : QPalette::Disabled, QPalette::WindowText);

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    if (pointed) {
        painter->setPen(Qt::NoPen);
        painter->setBrush(faint(palette, 0.07));
        painter->drawRoundedRect(r, 4, 4);
    }
    if (item->checkType != QStyleOptionMenuItem::NotCheckable && item->checked) {
        const QPointF c = at(0, kLeft).center();
        stroke(on ? accent : ink, {c + QPointF(-4.5, 0.5), c + QPointF(-1.5, 3.5), c + QPointF(4.5, -3)});
    }
    if (item->menuItemType == QStyleOptionMenuItem::SubMenu) {
        const QPointF c = at(r.width() - kRight, kRight).center();
        const qreal side = item->direction == Qt::RightToLeft ? -1 : 1;
        stroke(ink, {c + QPointF(-1 * side, -3.5), c + QPointF(2.5 * side, 0), c + QPointF(-1 * side, 3.5)});
    }
    painter->setPen(ink);
    painter->setFont(item->font);
    painter->drawText(at(kLeft, r.width() - kLeft - kRight), int(Qt::AlignVCenter | Qt::TextSingleLine | Qt::TextHideMnemonic | Qt::TextDontClip)
                          | int(visualAlignment(item->direction, Qt::AlignLeft)), item->text);
    painter->restore();
}
