#include "visualizeritem.h"
#include "audioanalyzer.h"

#include <QPainter>
#include <QPainterPath>
#include <algorithm>
#include <cmath>

namespace {
QColor mix(const QColor &a, const QColor &b, double t)
{
    t = std::clamp(t, 0.0, 1.0);
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t,
                            a.blueF() + (b.blueF() - a.blueF()) * t, a.alphaF() + (b.alphaF() - a.alphaF()) * t);
}

// Smooth curve (Catmull-Rom → Bézier) through the points.
QPainterPath smoothPath(const std::vector<QPointF> &pts, bool closed)
{
    QPainterPath path;
    const size_t n = pts.size();
    if (n < 2)
        return path;
    auto at = [&](long i) {
        if (closed)
            return pts[size_t((i % long(n) + long(n)) % long(n))];
        return pts[size_t(std::clamp(i, 0L, long(n) - 1))];
    };
    path.moveTo(pts[0]);
    const long segs = closed ? long(n) : long(n) - 1;
    for (long i = 0; i < segs; ++i) {
        const QPointF p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
        path.cubicTo(p1 + (p2 - p0) / 6.0, p2 - (p3 - p1) / 6.0, p2);
    }
    if (closed)
        path.closeSubpath();
    return path;
}
} // namespace

VisualizerItem::VisualizerItem(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &VisualizerItem::changed, this, [this] { update(); });
    if (auto *a = AudioAnalyzer::instance()) {
        connect(a, &AudioAnalyzer::frame, this, [this] {
            // Frames only arrive while audio is active or settling, so this costs nothing at rest.
            // A player at rest keeps still while the sound is read for something else (the app
            // window, the sample song), and only follows it down once that stops.
            const auto *sound = AudioAnalyzer::instance();
            if ((m_live || (!m_preview && !sound->active())) && isVisible() && opacity() > 0) {
                if (m_rainbow)
                    m_hueShift = std::fmod(m_hueShift + 0.002, 1.0);
                update();
            }
        });
    }
}

std::vector<float> VisualizerItem::resample(const std::vector<float> &src, int count, double gain, bool symmetric)
{
    const int n = std::clamp(count, 2, 128);
    std::vector<float> out(n, 0.f);
    if (src.size() < 2)
        return out;
    // Skip the very top of the spectrum (above ~12 kHz barely moves).
    const double span = src.size() * 0.92 - 1;
    const int half = symmetric ? (n + 1) / 2 : n;
    for (int i = 0; i < half; ++i) {
        const double pos = span * i / std::max(1, half - 1);
        const int i0 = int(pos);
        const double f = pos - i0;
        const double v = src[i0] * (1 - f) + src[std::min<size_t>(i0 + 1, src.size() - 1)] * f;
        const float val = float(std::clamp(v * gain, 0.0, 1.0));
        if (symmetric) { // bass in the middle, treble at the ends
            out[n / 2 + i < n ? n / 2 + i : n - 1] = val;
            out[std::max(0, (n - 1) / 2 - i)] = val;
        } else {
            out[i] = val;
        }
    }
    return out;
}

// Calm sample spectrum for gallery thumbnails when there is no sound.
static const std::vector<float> &previewSpectrum()
{
    static const std::vector<float> s = [] {
        std::vector<float> v(AudioAnalyzer::kBands);
        for (int i = 0; i < AudioAnalyzer::kBands; ++i) {
            const double x = (i + 0.5) / AudioAnalyzer::kBands;
            v[i] = float(0.16 + 0.55 * std::exp(-std::pow((x - 0.2) / 0.22, 2)) + 0.28 * std::exp(-std::pow((x - 0.62) / 0.18, 2))
                         + 0.06 * std::sin(x * 37.0));
        }
        return v;
    }();
    return s;
}

QColor VisualizerItem::colorAt(double t, double value) const
{
    if (m_rainbow)
        return QColor::fromHsvF(std::fmod(t + m_hueShift, 1.0), 0.65, 1.0, m_color.alphaF());
    Q_UNUSED(value)
    return mix(m_color, m_color2, t);
}

void VisualizerItem::paint(QPainter *p)
{
    p->setRenderHint(QPainter::Antialiasing);
    p->scale(m_renderScale, m_renderScale);
    const auto *a = AudioAnalyzer::instance();
    bool silent = true;
    if (a) {
        for (float b : a->bands()) {
            if (b > 0.02f) {
                silent = false;
                break;
            }
        }
    }
    const auto &src = (m_preview && (silent || !m_live)) || !a ? previewSpectrum() : a->bands();
    const auto v = resample(src, m_bandCount, m_gain, m_symmetric);
    if (m_style == QLatin1String("mirror"))
        paintBars(p, v, true);
    else if (m_style == QLatin1String("wave"))
        paintWave(p, v);
    else if (m_style == QLatin1String("radial"))
        paintRadial(p, v);
    else if (m_style == QLatin1String("circle"))
        paintCircle(p, v);
    else if (m_style == QLatin1String("dots"))
        paintDots(p, v);
    else if (m_style == QLatin1String("scope"))
        paintScope(p);
    else
        paintBars(p, v, false);
}

void VisualizerItem::paintBars(QPainter *p, const std::vector<float> &v, bool mirror)
{
    const double W = w(), H = h();
    const int n = int(v.size());
    const double slot = W / n;
    const double barW = std::max(1.0, slot * (1.0 - std::clamp(m_gap, 0.0, 0.9)));
    const double r = barW / 2 * std::clamp(m_roundness, 0.0, 1.0);

    QLinearGradient g(0, mirror ? 0 : H, 0, mirror ? H / 2 : 0);
    g.setColorAt(0, m_color);
    g.setColorAt(1, m_color2);
    if (mirror)
        g.setSpread(QGradient::ReflectSpread);
    p->setPen(Qt::NoPen);

    if (int(m_peakVals.size()) != n)
        m_peakVals.assign(n, 0.f);

    for (int i = 0; i < n; ++i) {
        const double bh = std::max(barW * 0.6, v[i] * H);
        const double x = i * slot + (slot - barW) / 2;
        const double y = mirror ? (H - bh) / 2 : H - bh;
        if (m_rainbow)
            p->setBrush(colorAt(double(i) / n, v[i]));
        else
            p->setBrush(g);
        p->drawRoundedRect(QRectF(x, y, barW, bh), r, r);

        if (m_peaks && !mirror) {
            m_peakVals[i] = std::max(m_peakVals[i] - 0.012f, v[i]);
            const double py = H - m_peakVals[i] * H - barW * 0.5 - 2;
            p->setBrush(m_rainbow ? colorAt(double(i) / n, 1) : m_color2);
            p->drawRoundedRect(QRectF(x, std::max(0.0, py), barW, std::max(2.0, barW * 0.4)), r, r);
        }
    }
}

void VisualizerItem::paintWave(QPainter *p, const std::vector<float> &v)
{
    const double W = w(), H = h(), lw = m_lineWidth;
    std::vector<QPointF> pts;
    const int n = int(v.size());
    for (int i = 0; i < n; ++i)
        pts.emplace_back(W * i / (n - 1), H - lw - v[i] * (H - lw * 2));
    QPainterPath line = smoothPath(pts, false);

    if (m_fill) {
        QPainterPath area = line;
        area.lineTo(W, H);
        area.lineTo(0, H);
        area.closeSubpath();
        QLinearGradient g(0, 0, 0, H);
        QColor top = m_color2, bottom = m_color2;
        top.setAlphaF(top.alphaF() * 0.6);
        bottom.setAlphaF(0);
        g.setColorAt(0, top);
        g.setColorAt(1, bottom);
        p->fillPath(area, g);
    }
    QLinearGradient sg(0, 0, W, 0);
    if (m_rainbow) {
        for (int i = 0; i <= 6; ++i)
            sg.setColorAt(i / 6.0, colorAt(i / 6.0, 1));
    } else {
        sg.setColorAt(0, m_color);
        sg.setColorAt(1, m_color);
    }
    p->setPen(QPen(QBrush(sg), lw, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p->setBrush(Qt::NoBrush);
    p->drawPath(line);
}

void VisualizerItem::paintRadial(QPainter *p, const std::vector<float> &v)
{
    const double W = w(), H = h();
    const QPointF c(W / 2, H / 2);
    const double R = std::min(W, H) / 2;
    const double r0 = R * std::clamp(m_innerRadius, 0.05, 0.95);
    const int n = int(v.size());
    const int total = n * 2; // mirrored: both halves of the circle match
    const double thick = std::max(1.0, 2 * M_PI * r0 / total * (1.0 - std::clamp(m_gap, 0.0, 0.9)));
    for (int k = 0; k < total; ++k) {
        const float val = v[k < n ? k : total - 1 - k];
        const double a = 2 * M_PI * k / total + M_PI / 2;
        const double len = std::max(thick * 0.5, val * (R - r0 - thick / 2));
        const QPointF dir(std::cos(a), std::sin(a));
        const QColor col = m_rainbow ? colorAt(double(k) / total, val) : mix(m_color, m_color2, val);
        p->setPen(QPen(col, thick, Qt::SolidLine, m_roundness > 0.5 ? Qt::RoundCap : Qt::FlatCap));
        p->drawLine(c + dir * (r0 + thick / 2), c + dir * (r0 + thick / 2 + len));
    }
}

void VisualizerItem::paintCircle(QPainter *p, const std::vector<float> &v)
{
    const double W = w(), H = h(), lw = m_lineWidth;
    const QPointF c(W / 2, H / 2);
    const double R = std::min(W, H) / 2 - lw;
    const double r0 = R * std::clamp(m_innerRadius, 0.05, 0.95);
    const int n = int(v.size());
    const int total = n * 2;
    std::vector<QPointF> pts;
    for (int k = 0; k < total; ++k) {
        const float val = v[k < n ? k : total - 1 - k];
        const double a = 2 * M_PI * k / total + M_PI / 2;
        const double r = r0 + val * (R - r0);
        pts.emplace_back(c.x() + std::cos(a) * r, c.y() + std::sin(a) * r);
    }
    const QPainterPath path = smoothPath(pts, true);
    if (m_fill) {
        QRadialGradient g(c, R);
        QColor inner = m_color2, outer = m_color2;
        inner.setAlphaF(inner.alphaF() * 0.15);
        outer.setAlphaF(outer.alphaF() * 0.55);
        g.setColorAt(r0 / R, inner);
        g.setColorAt(1, outer);
        p->fillPath(path, g);
    }
    QConicalGradient cg(c, 90);
    if (m_rainbow) {
        for (int i = 0; i <= 6; ++i)
            cg.setColorAt(i / 6.0, colorAt(i / 6.0, 1));
    } else {
        cg.setColorAt(0, m_color);
        cg.setColorAt(1, m_color);
    }
    p->setPen(QPen(QBrush(cg), lw, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p->setBrush(Qt::NoBrush);
    p->drawPath(path);
}

void VisualizerItem::paintDots(QPainter *p, const std::vector<float> &v)
{
    const double W = w(), H = h();
    const int n = int(v.size());
    const double cell = W / n;
    const double d = std::max(1.5, cell * (1.0 - std::clamp(m_gap, 0.0, 0.9)));
    const int rows = std::max(1, int(H / cell));
    p->setPen(Qt::NoPen);
    for (int i = 0; i < n; ++i) {
        const int lit = int(std::round(v[i] * rows));
        for (int r = 0; r < rows; ++r) {
            QColor col = m_rainbow ? colorAt(double(i) / n, v[i]) : mix(m_color, m_color2, double(r) / std::max(1, rows - 1));
            if (r >= lit)
                col.setAlphaF(col.alphaF() * 0.12);
            p->setBrush(col);
            const double x = i * cell + (cell - d) / 2, y = H - (r + 1) * cell + (cell - d) / 2;
            const double rr = d / 2 * std::clamp(m_roundness, 0.0, 1.0);
            p->drawRoundedRect(QRectF(x, y, d, d), rr, rr);
        }
    }
}

void VisualizerItem::paintScope(QPainter *p)
{
    const auto *a = AudioAnalyzer::instance();
    static std::vector<float> calm = [] {
        std::vector<float> w(AudioAnalyzer::kWave);
        for (int i = 0; i < AudioAnalyzer::kWave; ++i)
            w[i] = float(0.35 * std::sin(i * 0.2) * std::sin(i * 0.03));
        return w;
    }();
    const auto &wave = (m_preview && !m_live) || !a ? calm : a->wave();
    const double W = w(), H = h();
    std::vector<QPointF> pts;
    for (size_t i = 0; i < wave.size(); ++i)
        pts.emplace_back(W * i / (wave.size() - 1), H / 2 - std::clamp(wave[i] * m_gain, -1.0, 1.0) * (H / 2 - m_lineWidth));
    QLinearGradient g(0, 0, W, 0);
    if (m_rainbow) {
        for (int i = 0; i <= 6; ++i)
            g.setColorAt(i / 6.0, colorAt(i / 6.0, 1));
    } else {
        g.setColorAt(0, m_color);
        g.setColorAt(1, m_color2);
    }
    p->setPen(QPen(QBrush(g), m_lineWidth, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p->drawPath(smoothPath(pts, false));
}
