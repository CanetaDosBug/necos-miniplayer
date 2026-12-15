#pragma once

#include <QByteArray>
#include <QList>
#include <QString>

// Template packs (.necopack): a plain ZIP with several .neco players (and maybe a LICENSE and a
// README). Qt has no public ZIP reader, so this is a small one: stored and deflated files only,
// never written to disk, with limits on how many files and how many bytes come out (a pack is
// something people download and pass around).
namespace NecoPack {

struct Entry {
    QString name;    // path inside the archive, as written there
    QByteArray data; // uncompressed
};

struct Limits {
    int maxEntries = 200;                        // files in the archive
    qint64 maxEntryBytes = 40 * 1024 * 1024;     // one file, uncompressed
    qint64 maxTotalBytes = 160 * 1024 * 1024;    // everything, uncompressed
};

// Every file in the archive (folders left out), or {} with the reason in `error`. Names that
// could point outside a folder ("../x", "/etc/x", "C:\x") make the whole archive invalid.
QList<Entry> read(const QByteArray &zip, QString *error, const Limits &limits = {});

// Is this a name a pack may contain? (relative, no "..", no drive letters or backslashes)
bool safeName(const QString &name);

// Raw DEFLATE (RFC 1951) → bytes; stops (ok = false) past `maxOut` bytes or on broken data.
QByteArray inflate(const QByteArray &deflated, qint64 maxOut, bool *ok);
quint32 crc32(const QByteArray &data);

} // namespace NecoPack
