#include "likedsongs.h"

#include <QDir>
#include <QFile>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QtTest>

// The ♥ list: kept safe when its file gets damaged, tidy with its album-art copies, and a CSV
// export that a spreadsheet can't turn into formulas.
class TstLiked : public QObject
{
    Q_OBJECT

    static QString dataDir() { return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/necos-miniplayer"; }
    static QString listFile() { return dataDir() + "/liked-songs.json"; }
    static TrackInfo track(const QString &title, const QString &artist, const QString &art = {})
    {
        TrackInfo t;
        t.title = title;
        t.artist = artist;
        t.artUrl = art;
        return t;
    }
    static void writeFile(const QString &path, const QByteArray &data)
    {
        QFile f(path);
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write(data);
    }
    static QByteArray readFile(const QString &path)
    {
        QFile f(path);
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }

private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test-liked"));
    }
    void init()
    {
        QDir(dataDir()).removeRecursively();
        QDir().mkpath(dataDir());
    }
    void cleanupTestCase() { QDir(dataDir()).removeRecursively(); }

    void damagedListIsPutAside()
    {
        const QByteArray broken = "[{\"title\": \"Song I loved\", \"artist\": \"Some";
        writeFile(listFile(), broken);
        {
            LikedSongs liked(nullptr);
            QVERIFY(liked.list().isEmpty());
            QCOMPARE(readFile(listFile() + ".bad"), broken); // nothing lost
            QVERIFY(liked.toggle(track("New", "Song"), "App"));
        }
        LikedSongs again(nullptr);
        QCOMPARE(again.list().size(), 1);
        QCOMPARE(readFile(listFile() + ".bad"), broken);

        // Damaged again: the first backup is kept, the new one gets its own name.
        writeFile(listFile(), "not json");
        LikedSongs third(nullptr);
        QCOMPARE(readFile(listFile() + ".bad"), broken);
        QCOMPARE(readFile(listFile() + ".bad-2"), QByteArray("not json"));
    }

    void unrelatedArtSurvivesRemoval()
    {
        QVERIFY(QDir().mkpath(dataDir() + "/liked-art"));
        const QString path = dataDir() + "/liked-art/notes.img";
        writeFile(path, "keep");
        const QJsonObject item{{"title", "Song"}, {"art", QUrl::fromLocalFile(path).toString()}};
        writeFile(listFile(), QJsonDocument(QJsonArray{item}).toJson());
        LikedSongs liked(nullptr);
        liked.remove(0);
        QVERIFY(liked.list().isEmpty());
        QCOMPARE(readFile(path), QByteArray("keep"));
    }

    void artCopiesGoWithTheLastSong()
    {
        QTemporaryDir tmp;
        QImage img(8, 8, QImage::Format_RGB32);
        img.fill(Qt::magenta);
        QVERIFY(img.save(tmp.filePath("art.png")));
        const QString art = QUrl::fromLocalFile(tmp.filePath("art.png")).toString();
        LikedSongs liked(nullptr);
        QVERIFY(liked.toggle(track("One", "Band", art), "App"));
        QVERIFY(liked.toggle(track("Two", "Band", art), "App")); // same album
        const QString copy = QUrl(liked.list().first().toMap().value("art").toString()).toLocalFile();
        QVERIFY(copy.startsWith(dataDir() + "/liked-art/"));
        QVERIFY(QFile::exists(copy));
        QVERIFY(!liked.toggle(track("One", "Band"), "App")); // unliked: "Two" still shows it
        QVERIFY(QFile::exists(copy));
        liked.remove(0);
        QVERIFY(liked.list().isEmpty());
        QVERIFY(!QFile::exists(copy));

        // "Art" that isn't a picture is never copied.
        writeFile(tmp.filePath("secret.txt"), "my notes");
        QVERIFY(liked.toggle(track("Three", "Band", QUrl::fromLocalFile(tmp.filePath("secret.txt")).toString()), "App"));
        QCOMPARE(liked.list().first().toMap().value("art").toString(), QString());
        QVERIFY(QDir(dataDir() + "/liked-art").isEmpty());
        // Art on the web is kept as a link.
        QVERIFY(liked.toggle(track("Four", "Band", "https://example.com/a.jpg"), "App"));
        QCOMPARE(liked.list().first().toMap().value("art").toString(), QStringLiteral("https://example.com/a.jpg"));
    }

    void failedSaveKeepsTheListAndArt()
    {
        QTemporaryDir tmp;
        QImage img(8, 8, QImage::Format_RGB32);
        img.fill(Qt::cyan);
        QVERIFY(img.save(tmp.filePath("art.png")));
        LikedSongs liked(nullptr);
        const auto one = track("One", "Band", QUrl::fromLocalFile(tmp.filePath("art.png")).toString());
        QVERIFY(liked.toggle(one, "App"));
        const QString copy = QUrl(liked.list().first().toMap().value("art").toString()).toLocalFile();
        QVERIFY(QFile::rename(listFile(), listFile() + ".saved"));
        QVERIFY(QDir().mkdir(listFile())); // can't replace a folder
        QSignalSpy errors(&liked, &LikedSongs::saveFailed);
        QSignalSpy changes(&liked, &LikedSongs::changed);
        liked.remove(0);
        QVERIFY(liked.toggle(one, "App")); // still liked
        QVERIFY(!liked.toggle(track("Two", "Band"), "App"));
        QCOMPARE(errors.size(), 3);
        QVERIFY(changes.isEmpty());
        QVERIFY(liked.contains("One", "Band"));
        QVERIFY(!liked.contains("Two", "Band"));
        QVERIFY(QFile::exists(copy));

        img.fill(Qt::green);
        QVERIFY(img.save(tmp.filePath("other.png")));
        QVERIFY(!liked.toggle(track("Three", "Band", QUrl::fromLocalFile(tmp.filePath("other.png")).toString()), "App"));
        QCOMPARE(QDir(dataDir() + "/liked-art").entryList(QDir::Files).size(), 1);
        QVERIFY(QFile::exists(copy));

        LikedSongs unreadable(nullptr);
        QVERIFY(QDir().rmdir(listFile()));
        QVERIFY(QFile::rename(listFile() + ".saved", listFile()));
        QVERIFY(!unreadable.toggle(track("Two", "Band"), "App"));
        QVERIFY(LikedSongs(nullptr).contains("One", "Band"));
    }

    void csvCellsNeverBecomeFormulas()
    {
        LikedSongs liked(nullptr);
        QVERIFY(liked.toggle(track("=HYPERLINK(\"http://x\",\"hi\")", "+1 Band"), "@app"));
        QVERIFY(liked.toggle(track("-minus", "Normal \"quoted\""), "App"));
        QTemporaryDir tmp;
        QCOMPARE(liked.exportCsv(QUrl::fromLocalFile(tmp.filePath("liked"))), QString());
        const QString csv = QString::fromUtf8(readFile(tmp.filePath("liked.csv")));
        QVERIFY(readFile(tmp.filePath("liked.csv")).startsWith("\xEF\xBB\xBF" "title,")); // (for Excel's accents)
        QVERIFY2(csv.contains("\"'=HYPERLINK(\"\"http://x\"\",\"\"hi\"\")\",\"'+1 Band\""), qPrintable(csv));
        QVERIFY2(csv.contains("\"'@app\""), qPrintable(csv));
        QVERIFY2(csv.contains("\"'-minus\",\"Normal \"\"quoted\"\"\""), qPrintable(csv));
    }
};

QTEST_GUILESS_MAIN(TstLiked)
#include "tst_liked.moc"
