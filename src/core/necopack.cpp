#include "necopack.h"

#include <QCoreApplication>
#include <array>

namespace NecoPack {
namespace {

// ---- DEFLATE, after zlib's "puff" (Mark Adler): small and careful rather than fast ----

constexpr int kMaxBits = 15;

struct Huffman {
    std::array<short, kMaxBits + 1> count{};
    std::array<short, 288> symbol{};
};

struct Stream {
    const uchar *in = nullptr;
    qint64 size = 0, pos = 0;
    quint32 bitBuf = 0;
    int bitCount = 0;
    QByteArray out;
    qint64 maxOut = 0;
    bool error = false;

    int bits(int need)
    {
        quint32 val = bitBuf;
        while (bitCount < need) {
            if (pos >= size) {
                error = true;
                return 0;
            }
            val |= quint32(in[pos++]) << bitCount;
            bitCount += 8;
        }
        bitBuf = val >> need;
        bitCount -= need;
        return int(val & ((1u << need) - 1));
    }
    bool put(char c)
    {
        if (out.size() >= maxOut) {
            error = true;
            return false;
        }
        out.append(c);
        return true;
    }
};

// Builds a canonical Huffman table from code lengths. < 0 = over-subscribed (invalid), > 0 =
// incomplete (allowed: an unused code just fails when it shows up).
int construct(Huffman &h, const short *length, int n)
{
    h.count.fill(0);
    for (int s = 0; s < n; ++s)
        ++h.count[length[s]];
    if (h.count[0] == n)
        return 0;
    int left = 1;
    for (int len = 1; len <= kMaxBits; ++len) {
        left <<= 1;
        left -= h.count[len];
        if (left < 0)
            return left;
    }
    std::array<short, kMaxBits + 1> offs{};
    for (int len = 1; len < kMaxBits; ++len)
        offs[len + 1] = short(offs[len] + h.count[len]);
    for (int s = 0; s < n; ++s) {
        if (length[s] != 0)
            h.symbol[offs[length[s]]++] = short(s);
    }
    return left;
}

int decode(Stream &s, const Huffman &h)
{
    int code = 0, first = 0, index = 0;
    for (int len = 1; len <= kMaxBits; ++len) {
        code |= s.bits(1);
        if (s.error)
            return -1;
        const int count = h.count[len];
        if (code - count < first)
            return h.symbol[index + (code - first)];
        index += count;
        first += count;
        first <<= 1;
        code <<= 1;
    }
    return -1;
}

bool stored(Stream &s)
{
    s.bitBuf = 0;
    s.bitCount = 0;
    if (s.pos + 4 > s.size)
        return false;
    const int len = s.in[s.pos] | (s.in[s.pos + 1] << 8);
    const int nlen = s.in[s.pos + 2] | (s.in[s.pos + 3] << 8);
    s.pos += 4;
    if (len != (~nlen & 0xffff) || s.pos + len > s.size || s.out.size() + len > s.maxOut)
        return false;
    s.out.append(reinterpret_cast<const char *>(s.in + s.pos), len);
    s.pos += len;
    return true;
}

bool codes(Stream &s, const Huffman &lencode, const Huffman &distcode)
{
    static const short lbase[29] = {3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
                                    35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258};
    static const short lext[29] = {0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0};
    static const short dbase[30] = {1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769,
                                    1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577};
    static const short dext[30] = {0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13};
    for (;;) {
        int symbol = decode(s, lencode);
        if (symbol < 0 || s.error)
            return false;
        if (symbol < 256) {
            if (!s.put(char(symbol)))
                return false;
            continue;
        }
        if (symbol == 256)
            return true;
        symbol -= 257;
        if (symbol >= 29)
            return false;
        const int len = lbase[symbol] + s.bits(lext[symbol]);
        const int dsym = decode(s, distcode);
        if (dsym < 0 || dsym >= 30 || s.error)
            return false;
        const qint64 dist = dbase[dsym] + s.bits(dext[dsym]);
        if (s.error || dist > s.out.size())
            return false;
        for (int i = 0; i < len; ++i) { // the copy may overlap what it writes (runs)
            if (!s.put(s.out.at(s.out.size() - dist)))
                return false;
        }
    }
}

bool fixed(Stream &s)
{
    static Huffman lencode, distcode;
    static const bool built = [] {
        short lengths[288];
        int i = 0;
        for (; i < 144; ++i)
            lengths[i] = 8;
        for (; i < 256; ++i)
            lengths[i] = 9;
        for (; i < 280; ++i)
            lengths[i] = 7;
        for (; i < 288; ++i)
            lengths[i] = 8;
        construct(lencode, lengths, 288);
        for (i = 0; i < 30; ++i)
            lengths[i] = 5;
        construct(distcode, lengths, 30);
        return true;
    }();
    Q_UNUSED(built);
    return codes(s, lencode, distcode);
}

bool dynamic(Stream &s)
{
    static const short order[19] = {16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15};
    short lengths[320] = {};
    const int nlen = s.bits(5) + 257, ndist = s.bits(5) + 1, ncode = s.bits(4) + 4;
    if (s.error || nlen > 286 || ndist > 30)
        return false;
    int index = 0;
    for (; index < ncode; ++index)
        lengths[order[index]] = short(s.bits(3));
    for (; index < 19; ++index)
        lengths[order[index]] = 0;
    Huffman lencode, distcode;
    if (s.error || construct(lencode, lengths, 19) != 0) // the code-length code must be complete
        return false;
    index = 0;
    while (index < nlen + ndist) {
        int symbol = decode(s, lencode);
        if (symbol < 0 || s.error)
            return false;
        if (symbol < 16) {
            lengths[index++] = short(symbol);
            continue;
        }
        short len = 0;
        if (symbol == 16) {
            if (index == 0)
                return false;
            len = lengths[index - 1];
            symbol = 3 + s.bits(2);
        } else if (symbol == 17) {
            symbol = 3 + s.bits(3);
        } else {
            symbol = 11 + s.bits(7);
        }
        if (s.error || index + symbol > nlen + ndist)
            return false;
        while (symbol--)
            lengths[index++] = len;
    }
    if (lengths[256] == 0) // no end-of-block code
        return false;
    if (construct(lencode, lengths, nlen) < 0 || construct(distcode, lengths + nlen, ndist) < 0)
        return false;
    return codes(s, lencode, distcode);
}

quint16 u16(const uchar *p) { return quint16(p[0] | (p[1] << 8)); }
quint32 u32(const uchar *p) { return quint32(p[0]) | (quint32(p[1]) << 8) | (quint32(p[2]) << 16) | (quint32(p[3]) << 24); }

QString tr(const char *s) { return QCoreApplication::translate("NecoPack", s); }

} // namespace

QByteArray inflate(const QByteArray &deflated, qint64 maxOut, bool *ok)
{
    Stream s;
    s.in = reinterpret_cast<const uchar *>(deflated.constData());
    s.size = deflated.size();
    s.maxOut = maxOut;
    int last = 0;
    bool good = true;
    do {
        last = s.bits(1);
        const int type = s.bits(2);
        if (s.error) {
            good = false;
            break;
        }
        good = type == 0 ? stored(s) : type == 1 ? fixed(s) : type == 2 ? dynamic(s) : false;
    } while (good && !last);
    if (ok)
        *ok = good && !s.error;
    return good && !s.error ? s.out : QByteArray();
}

quint32 crc32(const QByteArray &data)
{
    static const auto table = [] {
        std::array<quint32, 256> t{};
        for (quint32 n = 0; n < 256; ++n) {
            quint32 c = n;
            for (int k = 0; k < 8; ++k)
                c = (c & 1) ? 0xedb88320u ^ (c >> 1) : c >> 1;
            t[n] = c;
        }
        return t;
    }();
    quint32 c = 0xffffffffu;
    for (const char ch : data)
        c = table[(c ^ uchar(ch)) & 0xff] ^ (c >> 8);
    return c ^ 0xffffffffu;
}

bool safeName(const QString &name)
{
    if (name.isEmpty() || name.startsWith(QLatin1Char('/')) || name.contains(QLatin1Char('\\')) || name.contains(QLatin1Char(':'))
        || name.contains(QChar(0)))
        return false;
    for (const auto &part : name.split(QLatin1Char('/'))) {
        if (part == QLatin1String(".."))
            return false;
    }
    return true;
}

QList<Entry> read(const QByteArray &zip, QString *error, const Limits &limits)
{
    auto fail = [error](const QString &why) {
        if (error)
            *error = why;
        return QList<Entry>();
    };
    const auto *d = reinterpret_cast<const uchar *>(zip.constData());
    const qint64 size = zip.size();
    // The end of the central directory: the last 22 bytes, or a little before (a zip comment).
    qint64 eocd = -1;
    for (qint64 p = size - 22; p >= 0 && p >= size - 22 - 65535; --p) {
        if (u32(d + p) == 0x06054b50) {
            eocd = p;
            break;
        }
    }
    if (eocd < 0)
        return fail(tr("This is not a template pack (not a ZIP file)"));
    const int count = u16(d + eocd + 10);
    const qint64 cdSize = u32(d + eocd + 12), cdOffset = u32(d + eocd + 16);
    if (count > limits.maxEntries)
        return fail(tr("This pack has too many files (max. %1)").arg(limits.maxEntries));
    if (cdOffset + cdSize > eocd)
        return fail(tr("This template pack is damaged"));

    QList<Entry> out;
    qint64 total = 0;
    qint64 p = cdOffset;
    for (int i = 0; i < count; ++i) {
        if (p + 46 > eocd || u32(d + p) != 0x02014b50)
            return fail(tr("This template pack is damaged"));
        const quint16 flags = u16(d + p + 8), method = u16(d + p + 10);
        const quint32 crc = u32(d + p + 16);
        const qint64 csize = u32(d + p + 20), usize = u32(d + p + 24);
        const int nameLen = u16(d + p + 28), extraLen = u16(d + p + 30), commentLen = u16(d + p + 32);
        const qint64 local = u32(d + p + 42);
        if (p + 46 + nameLen > eocd)
            return fail(tr("This template pack is damaged"));
        const QString name = QString::fromUtf8(reinterpret_cast<const char *>(d + p + 46), nameLen);
        p += 46 + nameLen + extraLen + commentLen;
        if (!safeName(name))
            return fail(tr("This pack has files with unsafe names: it was not imported"));
        if (name.endsWith(QLatin1Char('/')))
            continue; // a folder
        if (flags & 1)
            return fail(tr("Encrypted packs are not supported"));
        if (method != 0 && method != 8)
            return fail(tr("This pack uses a compression the app doesn't know"));
        if (usize > limits.maxEntryBytes || csize == 0xffffffff) // (ZIP64 sizes too)
            return fail(tr("A file in this pack is too large"));
        total += usize;
        if (total > limits.maxTotalBytes)
            return fail(tr("This pack is too large once unpacked"));
        if (local + 30 > size || u32(d + local) != 0x04034b50)
            return fail(tr("This template pack is damaged"));
        const qint64 start = local + 30 + u16(d + local + 26) + u16(d + local + 28);
        if (start + csize > size)
            return fail(tr("This template pack is damaged"));
        const QByteArray raw = QByteArray::fromRawData(reinterpret_cast<const char *>(d + start), csize);
        QByteArray data;
        if (method == 0) {
            data = QByteArray(raw.constData(), raw.size());
        } else {
            bool ok = false;
            data = inflate(raw, usize, &ok);
            if (!ok)
                return fail(tr("This template pack is damaged"));
        }
        if (data.size() != usize || crc32(data) != crc)
            return fail(tr("This template pack is damaged"));
        out.append({name, data});
    }
    return out;
}

} // namespace NecoPack
