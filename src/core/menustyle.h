#pragma once

#include <QProxyStyle>

class QMenu;

// The player's menu, drawn like the menus of the app's window (qml/ui/ThemeMenu.qml) on every
// system. The desktops' own styles take only some of the app's dark colors.
class MenuStyle : public QProxyStyle
{
    Q_OBJECT
public:
    explicit MenuStyle(QObject *parent);
    // The menu and every menu inside it: none takes the style or the font of the one it opens from.
    void dress(QMenu *menu);

    int pixelMetric(PixelMetric metric, const QStyleOption *option = nullptr, const QWidget *widget = nullptr) const override;
    QSize sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &contents, const QWidget *widget) const override;
    void drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget = nullptr) const override;
    void drawControl(ControlElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget = nullptr) const override;
};
