#pragma once

#include <QColor>
#include <QQuickPaintedItem>
#include <QtQml/qqmlregistration.h>
#include <vector>

// Draws the AudioAnalyzer spectrum straight from C++ (no arrays through JavaScript).
// `renderScale` keeps it crisp when the player is zoomed (editor zoom / player scale): the item is
// created `renderScale`× bigger and scaled back down in QML.
// `preview` (gallery thumbnails only) shows a calm sample spectrum when there is no sound.
class VisualizerItem : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    // bars | mirror | wave | radial | circle | dots | scope
    Q_PROPERTY(QString style MEMBER m_style NOTIFY changed)
    Q_PROPERTY(int bands MEMBER m_bandCount NOTIFY changed)
    Q_PROPERTY(QColor color MEMBER m_color NOTIFY changed)
    Q_PROPERTY(QColor color2 MEMBER m_color2 NOTIFY changed)
    Q_PROPERTY(double gap MEMBER m_gap NOTIFY changed)
    Q_PROPERTY(double roundness MEMBER m_roundness NOTIFY changed)
    Q_PROPERTY(double lineWidth MEMBER m_lineWidth NOTIFY changed)
    Q_PROPERTY(double innerRadius MEMBER m_innerRadius NOTIFY changed)
    Q_PROPERTY(double gain MEMBER m_gain NOTIFY changed)
    Q_PROPERTY(bool peaks MEMBER m_peaks NOTIFY changed)
    Q_PROPERTY(bool fill MEMBER m_fill NOTIFY changed)
    Q_PROPERTY(bool symmetric MEMBER m_symmetric NOTIFY changed)
    Q_PROPERTY(bool rainbow MEMBER m_rainbow NOTIFY changed)
    Q_PROPERTY(double renderScale MEMBER m_renderScale NOTIFY changed)
    Q_PROPERTY(bool live MEMBER m_live NOTIFY changed)
    Q_PROPERTY(bool preview MEMBER m_preview NOTIFY changed)

public:
    explicit VisualizerItem(QQuickItem *parent = nullptr);
    void paint(QPainter *p) override;

    // Spectrum resampled to `count` bars (public for tests).
    static std::vector<float> resample(const std::vector<float> &src, int count, double gain, bool symmetric);

signals:
    void changed();

private:
    QColor colorAt(double t, double value) const;
    void paintBars(QPainter *p, const std::vector<float> &v, bool mirror);
    void paintWave(QPainter *p, const std::vector<float> &v);
    void paintRadial(QPainter *p, const std::vector<float> &v);
    void paintCircle(QPainter *p, const std::vector<float> &v);
    void paintDots(QPainter *p, const std::vector<float> &v);
    void paintScope(QPainter *p);

    double w() const { return width() / m_renderScale; }
    double h() const { return height() / m_renderScale; }

    QString m_style = QStringLiteral("bars");
    int m_bandCount = 32;
    QColor m_color = Qt::white;
    QColor m_color2 = Qt::white;
    double m_gap = 0.3;
    double m_roundness = 1.0;
    double m_lineWidth = 2.0;
    double m_innerRadius = 0.5;
    double m_gain = 1.0;
    bool m_peaks = false;
    bool m_fill = true;
    bool m_symmetric = false;
    bool m_rainbow = false;
    double m_renderScale = 1.0;
    bool m_live = true;
    bool m_preview = false;
    double m_hueShift = 0;
    std::vector<float> m_peakVals;
};
