#pragma once

#include <QColor>
#include <QObject>
#include <QPointer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <memory>
#include <vector>

class QWindow;
class ScreenPane;

// A color from anywhere on the screen. Most Linux desktops have a picker of their own (reached
// through the "portal"); elsewhere every screen is frozen for a moment, with a loupe at the mouse.
class ScreenColor : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)

public:
    explicit ScreenColor(QObject *parent = nullptr);
    ~ScreenColor() override;
    bool available() const { return m_portal || m_freezes; }
    Q_INVOKABLE void pick();

signals:
    void availableChanged();
    void picked(const QColor &color);
    void ended(); // without a color

private slots:
    void answered(uint code, const QVariantMap &results); // (the portal)

private:
    void freeze();
    void finish(const QColor &color);
    std::vector<std::unique_ptr<ScreenPane>> m_panes;
    QPointer<QWindow> m_back; // has the keyboard again afterwards
    QString m_request;
    bool m_portal = false;
    bool m_freezes = false;
    bool m_busy = false;
};
