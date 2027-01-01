#include "wholefile.h"

#include <QSaveFile>
#include <QThread>

bool writeWholeFile(const QString &path, const QByteArray &data)
{
    // Windows won't replace a file that another program is reading just then: an antivirus looks at
    // every file as soon as it is written, OBS at its texts. They let go of it in a moment.
#ifdef Q_OS_WIN
    constexpr int tries = 5;
#else
    constexpr int tries = 1;
#endif
    for (int n = 1;; ++n) {
        QSaveFile f(path);
        if (!f.open(QIODevice::WriteOnly) || f.write(data) != data.size())
            return false;
        if (f.commit())
            return true;
        if (n == tries)
            return false;
        QThread::msleep(20 * n);
    }
}
