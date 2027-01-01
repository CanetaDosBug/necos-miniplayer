#pragma once

#include "mediabackend.h"

#include <QHash>
#include <QString>
#include <QStringList>

// Decides which apps (and which media inside browsers) the player shows, so a TikTok or YouTube
// video in a browser tab doesn't take over while your favorite song is paused in Spotify.
//   always: everything from this app      music: only what looks like music      never: nothing
class SourceFilter
{
public:
    enum Rule { Always, MusicOnly, Never };

    SourceFilter();

    // "org.mpris.MediaPlayer2.brave.instance2" → "brave"; Windows "Spotify.exe" → "spotify".
    static QString appKey(const QString &playerId);
    // What to call a Windows app, which only has an id: "com.squirrel.TIDAL.TIDAL" → "TIDAL".
    static QString displayName(const QString &playerId);
    static Rule defaultRule(const QString &appKey);
    // Chrome, Firefox, Brave, Edge…: one media player for every tab.
    static bool isBrowser(const QString &appKey);
    // Whether a browser's system player and an extension's tab can be the same browser.
    static bool sameBrowser(const QString &app, const QString &tab);
    // Whether a running program ("TIDALPlayer", without the .exe) is this app, or plays for it.
    static bool runs(const QString &appKey, const QString &program);
    static bool looksLikeMusic(const TrackInfo &track);
    static QString ruleName(Rule r);
    static Rule ruleFromName(const QString &name, Rule fallback);

    Rule rule(const QString &appKey) const;
    void setRule(const QString &appKey, Rule rule); // saved
    bool allows(const QString &playerId, const TrackInfo &track) const;

    // Apps seen at least once (key → display name), so they can be set up even when closed.
    QHash<QString, QString> seen() const { return m_seen; }
    // The name version 1.4 gave it, when it takes the place of that one (or nothing).
    QString remember(const QString &playerId, const QString &displayName);

private:
    QHash<QString, Rule> m_rules;
    QHash<QString, QString> m_seen;
};
