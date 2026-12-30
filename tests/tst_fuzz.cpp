// Damaged input through the real parsers: players (.neco), packs (.necopack), lyrics and the
// extension's messages. A fixed seed, so a failure happens again the same way. Nothing may crash,
// and what comes out stays inside the limits (run it in a sanitizer build to see more).
#include "browserbridge.h"
#include "lyrics.h"
#include "necopack.h"
#include "skinmanager.h"

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRandomGenerator>
#include <QSettings>
#include <QStandardPaths>
#include <QtTest>
#ifdef HAVE_WEBSOCKETS
#include <QWebSocket>
#endif

namespace {
QRandomGenerator rng(20261230);
int pick(int n) { return n > 0 ? int(rng.bounded(n)) : 0; }

QByteArray damage(QByteArray b)
{
    static const char *const bits[] = {"{", "}", "[", "]", "\"", ",", ":", "1e999", "-1", "null", "[[[[[[[[", "\\u0000", "\xff", "\n", "<", "[00:"};
    for (int n = 1 + pick(4); n > 0; --n) {
        const int at = pick(int(b.size()) + 1);
        switch (pick(5)) {
        case 0: b.insert(at, bits[pick(int(std::size(bits)))]); break;
        case 1: b.remove(at, 1 + pick(40)); break;
        case 2: if (at < b.size()) b[at] = char(b[at] ^ (1 << pick(8))); break;
        case 3: b.insert(at, b.mid(pick(int(b.size())), pick(200))); break;
        default: if (pick(8) == 0) b.truncate(at); break;
        }
    }
    return b;
}

// A valid JSON value put where another kind was expected.
QJsonValue hostile()
{
    switch (pick(10)) {
    case 0: return 1e308;
    case 1: return -1e308;
    case 2: return 0;
    case 3: return QJsonValue::Null;
    case 4: return true;
    case 5: return QString(pick(3000), QLatin1Char('x'));
    case 6: return QStringLiteral("auto:nothing");
    case 7: return QJsonArray{1, QJsonArray{}, QStringLiteral("a")};
    case 8: return QJsonObject{{QStringLiteral("type"), QStringLiteral("frame")}};
    default: return QStringLiteral("asset:missing");
    }
}

QJsonValue twist(const QJsonValue &v)
{
    if (pick(12) == 0)
        return hostile();
    if (v.isObject()) {
        QJsonObject o = v.toObject();
        for (const auto &k : o.keys())
            o[k] = twist(o.value(k));
        return o;
    }
    if (v.isArray()) {
        QJsonArray a;
        for (const auto &e : v.toArray())
            a.append(twist(e));
        return a;
    }
    return v;
}

void put16(QByteArray &b, quint32 v) { b.append(char(v)).append(char(v >> 8)); }
void put32(QByteArray &b, quint32 v) { put16(b, v); put16(b, v >> 16); }

QByteArray zip(const QList<QPair<QByteArray, QByteArray>> &files)
{
    QByteArray out, dir;
    bool deflate = false;
    for (const auto &[name, data] : files) {
        // qCompress: length (4), zlib header (2), DEFLATE, checksum (4).
        deflate = !deflate;
        const QByteArray packed = deflate ? qCompress(data).mid(6).chopped(4) : data;
        const quint32 at = quint32(out.size());
        put32(out, 0x04034b50); put16(out, 20); put16(out, 0); put16(out, deflate ? 8 : 0); put32(out, 0);
        put32(out, NecoPack::crc32(data)); put32(out, quint32(packed.size())); put32(out, quint32(data.size()));
        put16(out, quint32(name.size())); put16(out, 0); out += name; out += packed;
        put32(dir, 0x02014b50); put16(dir, 20); put16(dir, 20); put16(dir, 0); put16(dir, deflate ? 8 : 0); put32(dir, 0);
        put32(dir, NecoPack::crc32(data)); put32(dir, quint32(packed.size())); put32(dir, quint32(data.size()));
        put16(dir, quint32(name.size())); put16(dir, 0); put16(dir, 0); put16(dir, 0); put16(dir, 0); put32(dir, 0); put32(dir, at);
        dir += name;
    }
    const quint32 cdOffset = quint32(out.size());
    out += dir;
    put32(out, 0x06054b50); put16(out, 0); put16(out, 0); put16(out, quint32(files.size())); put16(out, quint32(files.size()));
    put32(out, quint32(dir.size())); put32(out, cdOffset); put16(out, 0);
    return out;
}

QByteArray resource(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}
} // namespace

class TstFuzz : public QObject
{
    Q_OBJECT
private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test-fuzz"));
        QSettings().clear();
    }

    void players()
    {
        const QByteArray json = resource(QStringLiteral(":/skins/synthwave.neco"));
        QVERIFY(!SkinManager::validateJson(json).isEmpty());
        const QJsonObject skin = QJsonDocument::fromJson(json).object();
        for (int i = 0; i < 400; ++i) {
            const QByteArray bad = i % 2 ? damage(json) : QJsonDocument(twist(skin).toObject()).toJson(QJsonDocument::Compact);
            QString error;
            const QString ok = SkinManager::validateJson(bad, &error);
            QCOMPARE(ok.isEmpty(), !error.isEmpty());
            if (ok.isEmpty())
                continue;
            const QJsonObject out = QJsonDocument::fromJson(ok.toUtf8()).object();
            QVERIFY(out.value(QStringLiteral("elements")).toArray().size() <= 300);
            BrowserBridge::themeFromSkin(out); // what is accepted gets used
        }
    }

    void packs()
    {
        const QByteArray text = QByteArray("{\"a\":1}").repeated(200);
        const QByteArray good = zip({{"a.neco", text}, {"LICENSE", "free"}, {"dir/b.neco", text}});
        QString error;
        QCOMPARE(NecoPack::read(good, &error).size(), 3);
        NecoPack::Limits limits;
        limits.maxEntries = 8;
        limits.maxEntryBytes = 4096;
        limits.maxTotalBytes = 6000;
        for (int i = 0; i < 4000; ++i) {
            QByteArray bad = good;
            // Sizes and offsets live in two-byte fields: hit them more often than by chance.
            if (i % 2) {
                for (int n = 1 + pick(3); n > 0; --n)
                    bad[pick(int(bad.size()))] = char(pick(2) ? 0xff : pick(256));
            } else {
                bad = damage(bad);
            }
            qint64 total = 0;
            const auto entries = NecoPack::read(bad, &error, limits);
            for (const auto &e : entries) {
                QVERIFY(NecoPack::safeName(e.name));
                total += e.data.size();
            }
            QVERIFY(entries.size() <= limits.maxEntries && total <= limits.maxTotalBytes);
            bool ok = false;
            QVERIFY(NecoPack::inflate(bad.mid(pick(int(bad.size()))), 5000, &ok).size() <= 5000);
        }
    }

    void lyrics()
    {
        const QByteArray lrc = "[ar:x]\n[offset:+200]\n[00:01.00]<00:01.00>one <00:01.50>two <00:02.00>\n[00:03][01:03.5]chorus\n[00:05]\n";
        for (int i = 0; i < 2000; ++i) {
            const auto lines = Lyrics::parseLrc(QString::fromUtf8(damage(lrc)));
            Lyrics::buildTimeline(lines, pick(2) ? 100000 : 0);
            Lyrics::lineAt(lines, pick(200000));
        }
        QVERIFY(Lyrics::parseLrc(QStringLiteral("[offset:-9223372036854775807]\n[00:01]a")).value(0).ms >= 0);
        const QString bomb = QStringLiteral("[0:01]").repeated(50000) + QStringLiteral("<0:01>word ").repeated(50000);
        QVERIFY(Lyrics::parseLrc(bomb).size() <= 3000);
        QVERIFY(Lyrics::parseLrc(QStringLiteral("[0:01]a\n").repeated(100000)).size() <= 3000);
    }

    void bridgeMessages()
    {
#ifndef HAVE_WEBSOCKETS
        QSKIP("built without Qt WebSockets");
#else
        BrowserBridge bridge(nullptr, 0);
        bridge.activate();
        QWebSocket socket(QStringLiteral("chrome-extension://fuzz"));
        QStringList received;
        connect(&socket, &QWebSocket::textMessageReceived, &socket, [&received](const QString &t) { received << t; });
        socket.open(QUrl(QStringLiteral("ws://127.0.0.1:%1").arg(bridge.port())));
        QTRY_COMPARE(socket.state(), QAbstractSocket::ConnectedState);
        socket.sendTextMessage(QStringLiteral("{\"t\":\"pair\",\"code\":\"%1\",\"browser\":\"Brave\"}").arg(bridge.pairingCode()));
        QTRY_COMPARE(bridge.browsers().size(), 1);
        const QJsonObject tab{{QStringLiteral("t"), QStringLiteral("tab")}, {QStringLiteral("tab"), 1}, {QStringLiteral("title"), QStringLiteral("S")},
                              {QStringLiteral("position"), 1}, {QStringLiteral("length"), 2}, {QStringLiteral("volume"), 0.5},
                              {QStringLiteral("shuffle"), true}, {QStringLiteral("repeat"), QStringLiteral("None")}, {QStringLiteral("liked"), false}};
        for (int i = 0; i < 1500; ++i) {
            QJsonObject o = tab;
            o[QStringLiteral("tab")] = pick(60);
            for (const auto &k : o.keys()) {
                // (the type mostly stays, so the fields behind it get read)
                if (pick(k == QStringLiteral("t") ? 30 : 6) == 0)
                    o[k] = hostile();
            }
            if (pick(10) == 0)
                o[QStringLiteral("t")] = pick(2) ? QStringLiteral("gone") : QStringLiteral("hello");
            const QByteArray bytes = QJsonDocument(o).toJson(QJsonDocument::Compact);
            socket.sendTextMessage(QString::fromUtf8(i % 3 ? bytes : damage(bytes)));
        }
        // Still there and listening after all that. (A hello without the token unpaired it.)
        received.clear();
        socket.sendTextMessage(QStringLiteral("{\"t\":\"hello\",\"browser\":\"last\"}"));
        QTRY_VERIFY_WITH_TIMEOUT(!received.filter(QStringLiteral("welcome")).isEmpty(), 10000);
        socket.sendTextMessage(QString(400 * 1024, QLatin1Char('x'))); // too big: hung up on
        QTRY_VERIFY(socket.state() != QAbstractSocket::ConnectedState);
        QVERIFY(bridge.listening());
#endif
    }
};

QTEST_MAIN(TstFuzz)
#include "tst_fuzz.moc"
