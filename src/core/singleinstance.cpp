#include "singleinstance.h"

#include <QDir>
#include <QFile>
#include <QStandardPaths>

#ifdef Q_OS_WIN
#include <QCryptographicHash>
#else
#include <cerrno>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace {
#ifndef Q_OS_WIN
// A socket's path can't be longer than about 100 bytes.
bool fitsSocket(const QString &path)
{
    return path.toLocal8Bit().size() < 100;
}

// A folder of our own inside a shared one (/tmp): made only open to this user, and refused when it
// is someone else's, a link, or can't be made private. Anyone can create a name in /tmp first.
bool privateFolder(const QString &dir)
{
    const QByteArray path = QFile::encodeName(dir);
    if (::mkdir(path.constData(), 0700) != 0 && errno != EEXIST)
        return false;
    struct stat st;
    if (::lstat(path.constData(), &st) != 0 || !S_ISDIR(st.st_mode) || st.st_uid != ::getuid())
        return false;
    if ((st.st_mode & 077) != 0 && ::chmod(path.constData(), 0700) != 0)
        return false;
    return true;
}

// The folder for both the socket and the lock (they go together: two launches that find the same
// socket also find the same lock). Empty: none that is safely ours.
QString instanceFolder()
{
    const QString file = QStringLiteral("/necos-miniplayer-%1.socket").arg(::getuid());
    // The runtime folder is private to the user already (Qt checks it is ours and 0700).
    const QString runtime = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (!runtime.isEmpty() && fitsSocket(runtime + file))
        return runtime;
    // Too deep: a private folder in the temporary folder, or in /tmp.
    const QString own = QStringLiteral("/necos-miniplayer-%1").arg(::getuid());
    for (const QString &tmp : {QDir::tempPath(), QStringLiteral("/tmp")}) {
        if (!tmp.isEmpty() && fitsSocket(tmp + own + file) && privateFolder(tmp + own))
            return tmp + own;
    }
    return {};
}
#endif
}

QString SingleInstance::socketName()
{
#ifdef Q_OS_WIN
    QString user = qEnvironmentVariable("USERNAME");
    if (user.isEmpty()) // (unlikely) the home folder is just as unique per user
        user = QString::fromLatin1(QCryptographicHash::hash(QDir::homePath().toUtf8(), QCryptographicHash::Sha1).toHex().left(16));
    return QStringLiteral("necos-miniplayer-") + user;
#else
    const QString dir = instanceFolder();
    return dir.isEmpty() ? QString() : dir + QStringLiteral("/necos-miniplayer-%1.socket").arg(::getuid());
#endif
}

QString SingleInstance::lockPath()
{
#ifdef Q_OS_WIN
    // (RuntimeLocation is the home folder on Windows: the lock goes with the app's local data)
    QString dir = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    if (dir.isEmpty() || !QDir().mkpath(dir))
        dir = QDir::tempPath();
    return dir + QStringLiteral("/necos-miniplayer.lock");
#else
    QString dir = instanceFolder();
    if (dir.isEmpty()) // (no socket either: the lock still keeps two launches apart)
        dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (dir.isEmpty())
        dir = QDir::tempPath();
    return dir + QStringLiteral("/necos-miniplayer-%1.lock").arg(::getuid());
#endif
}
