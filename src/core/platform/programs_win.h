#pragma once

#include <windows.h>

#include <QDir>
#include <QFileInfo>
#include <QString>
#include <vector>

// The file a running program was started from ("" = it can't be told).
inline QString programFile(DWORD pid)
{
    QString file;
    if (HANDLE h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid)) {
        std::vector<wchar_t> path(32768); // (the longest a path can be)
        DWORD size = DWORD(path.size());
        if (QueryFullProcessImageNameW(h, 0, path.data(), &size))
            file = QDir::fromNativeSeparators(QString::fromWCharArray(path.data(), int(size)));
        CloseHandle(h);
    }
    return file;
}

// "TIDALPlayer", for C:/…/TIDALPlayer.exe
inline QString programName(const QString &file) { return QFileInfo(file).completeBaseName(); }
