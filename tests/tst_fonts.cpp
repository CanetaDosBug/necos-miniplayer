// The app's own letters: every weight is drawn as heavy as it is meant to be. (Qt 6.8 on Windows
// gave all the weights of a font with two axes the letters of the thinnest.)
#include <QDirIterator>
#include <QFile>
#include <QFontDatabase>
#include <QImage>
#include <QPainter>
#include <QtTest>

class TstFonts : public QObject
{
    Q_OBJECT
private:
    // How wide the stem of an "l" is, in hundredths of the size of the letters.
    static double stem(const QString &family, int weight, bool italic)
    {
        QFont font(family);
        font.setPixelSize(200);
        font.setWeight(QFont::Weight(weight));
        font.setItalic(italic);
        font.setStyleStrategy(QFont::NoSubpixelAntialias);
        QImage page(400, 300, QImage::Format_Grayscale8);
        page.fill(Qt::white);
        QPainter painter(&page);
        painter.setFont(font);
        painter.drawText(100, 220, QStringLiteral("l"));
        painter.end();
        const uchar *row = page.constScanLine(150);
        double ink = 0;
        for (int x = 0; x < page.width(); ++x)
            ink += 255 - row[x];
        return ink / 255 / 2;
    }

private slots:
    void initTestCase()
    {
        for (QDirIterator it(QStringLiteral(":/fonts"), {QStringLiteral("*.ttf"), QStringLiteral("*.otf")}, QDir::Files); it.hasNext();) {
            QFile file(it.next());
            QVERIFY(file.open(QIODevice::ReadOnly));
            QVERIFY2(QFontDatabase::addApplicationFontFromData(file.readAll()) >= 0, qPrintable(file.fileName()));
        }
    }

    void weights_data()
    {
        QTest::addColumn<QString>("family");
        QTest::addColumn<int>("weight");
        QTest::addColumn<double>("expected");
        const struct { const char *family; int weight; double stem; } all[] = {
            {"Adwaita Sans", 200, 4.4}, {"Adwaita Sans", 400, 8.8}, {"Adwaita Sans", 500, 10.7}, {"Adwaita Sans", 600, 12.7}, {"Adwaita Sans", 700, 14.7},
            {"Libre Franklin", 400, 8.5}, {"Libre Franklin", 600, 13.0}, {"Libre Franklin", 700, 15.4}, {"Libre Franklin", 900, 20.0},
            {"Libre Caslon Text", 400, 10.2}, {"Libre Caslon Text", 700, 15.3}, {"Manrope", 400, 7.3}, {"Manrope", 700, 12.0}};
        for (const auto &a : all)
            QTest::addRow("%s %d", a.family, a.weight) << QString::fromLatin1(a.family) << a.weight << a.stem;
    }
    void weights()
    {
        QFETCH(QString, family);
        QFETCH(int, weight);
        QFETCH(double, expected);
        for (const bool italic : {false, true}) {
            if (italic && family == QLatin1String("Manrope")) // (it has none: see test_slantedLettersKeepTheirWeight)
                continue;
            const double drawn = stem(family, weight, italic);
            QVERIFY2(qAbs(drawn - expected) < 0.9, qPrintable(QStringLiteral("%1, %2: %3").arg(family, italic ? QStringLiteral("italic") : QStringLiteral("upright")).arg(drawn)));
        }
    }
};

QTEST_MAIN(TstFonts)
#include "tst_fonts.moc"
