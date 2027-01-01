#pragma once

#include <QByteArray>
#include <QString>

// Writes a file all or nothing: the old one stays as it was until the new one is complete (a full
// disk or a crash halfway never leaves half a player behind).
bool writeWholeFile(const QString &path, const QByteArray &data);
