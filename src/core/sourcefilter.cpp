#include "sourcefilter.h"

#include <QRegularExpression>
#include <QSettings>
#include <QUrl>

namespace {
// Apps made for music: shown whatever they play.
const QStringList kMusicApps = {
    QStringLiteral("spotify"), QStringLiteral("vlc"), QStringLiteral("rhythmbox"), QStringLiteral("elisa"),
    QStringLiteral("strawberry"), QStringLiteral("clementine"), QStringLiteral("amarok"), QStringLiteral("audacious"),
    QStringLiteral("lollypop"), QStringLiteral("cantata"), QStringLiteral("quodlibet"), QStringLiteral("deadbeef"),
    QStringLiteral("cider"), QStringLiteral("tidal-hifi"), QStringLiteral("youtubemusic"), QStringLiteral("youtube-music"),
    QStringLiteral("spotube"), QStringLiteral("harmonoid"), QStringLiteral("g4music"), QStringLiteral("amberol"),
    QStringLiteral("gapless"), QStringLiteral("tauon"), QStringLiteral("mpd"), QStringLiteral("feishin"),
    QStringLiteral("sonixd"), QStringLiteral("nuclear"), QStringLiteral("museeks"), QStringLiteral("plexamp"),
    QStringLiteral("deezer"), QStringLiteral("kew"), QStringLiteral("ncspot"), QStringLiteral("spotifyd"),
    QStringLiteral("spotify_player"), QStringLiteral("psst"), QStringLiteral("audiotube"), QStringLiteral("juk"),
    QStringLiteral("kasts"), QStringLiteral("shortwave"), QStringLiteral("goodvibes"), QStringLiteral("sayonara"),
    QStringLiteral("exaile"), QStringLiteral("musikcube"), QStringLiteral("foobar2000"), QStringLiteral("musicbee"),
    QStringLiteral("aimp"), QStringLiteral("winamp"), QStringLiteral("itunes"), QStringLiteral("applemusic"),
    QStringLiteral("mediaplayer"), QStringLiteral("tidal"), QStringLiteral("amazonmusic"), QStringLiteral("qobuz"),
    QStringLiteral("cmus"), QStringLiteral("qmmp"), QStringLiteral("pragha"), QStringLiteral("guayadeque"),
    QStringLiteral("gmusicbrowser"), QStringLiteral("gnomemusic"), QStringLiteral("decibels"), QStringLiteral("euphonica"),
    QStringLiteral("supersonic"), QStringLiteral("high-tide"), QStringLiteral("monophony"), QStringLiteral("music"), // (elementary's)
    QStringLiteral("mediamonkey"), QStringLiteral("dopamine"), QStringLiteral("tuner"), QStringLiteral("radiotray-ng"),
    QStringLiteral("spot"), QStringLiteral("podcasts"), QStringLiteral("deezer-desktop"),
};
const QStringList kMusicHosts = {
    QStringLiteral("music.youtube.com"), QStringLiteral("open.spotify.com"), QStringLiteral("soundcloud.com"),
    QStringLiteral("deezer.com"), QStringLiteral("tidal.com"), QStringLiteral("listen.tidal.com"), QStringLiteral("music.apple.com"),
    QStringLiteral("bandcamp.com"), QStringLiteral("music.amazon.com"), QStringLiteral("pandora.com"), QStringLiteral("last.fm"),
};
const QStringList kVideoHosts = {
    QStringLiteral("youtube.com"), QStringLiteral("youtu.be"), QStringLiteral("tiktok.com"), QStringLiteral("instagram.com"),
    QStringLiteral("twitch.tv"), QStringLiteral("netflix.com"), QStringLiteral("primevideo.com"), QStringLiteral("disneyplus.com"),
    QStringLiteral("x.com"), QStringLiteral("twitter.com"), QStringLiteral("facebook.com"), QStringLiteral("reddit.com"),
    QStringLiteral("vimeo.com"), QStringLiteral("dailymotion.com"), QStringLiteral("kick.com"),
};

const QStringList kBrowsers = {
    QStringLiteral("chrome"), QStringLiteral("chromium"), QStringLiteral("brave"), QStringLiteral("firefox"),
    QStringLiteral("msedge"), QStringLiteral("vivaldi"), QStringLiteral("opera"), QStringLiteral("librewolf"),
    QStringLiteral("waterfox"), QStringLiteral("floorp"), QStringLiteral("zen"), QStringLiteral("thorium"),
    QStringLiteral("yandex"), QStringLiteral("arc"), QStringLiteral("epiphany"), QStringLiteral("falkon"),
    QStringLiteral("qutebrowser"), QStringLiteral("helium"),
};

bool hostIn(const QString &host, const QStringList &list)
{
    for (const auto &h : list) {
        if (host == h || host.endsWith(QLatin1Char('.') + h))
            return true;
    }
    return false;
}

// Names that start like a web address read backwards ("io.bassi.Amberol") end with the app's own.
bool appAtTheEnd(const QString &name)
{
    return name.count(QLatin1Char('.')) > 1 && name.indexOf(QLatin1Char('.')) <= 4;
}

QString settingsKey(const QString &appKey) { return QString(appKey).replace(QLatin1Char('/'), QLatin1Char('_')); }
} // namespace

SourceFilter::SourceFilter()
{
    QSettings s;
    s.beginGroup(QStringLiteral("sources"));
    s.beginGroup(QStringLiteral("rules"));
    for (const auto &k : s.childKeys())
        m_rules.insert(k, ruleFromName(s.value(k).toString(), defaultRule(k)));
    s.endGroup();
    s.beginGroup(QStringLiteral("names"));
    for (const auto &k : s.childKeys())
        m_seen.insert(k, s.value(k).toString());
}

QString SourceFilter::appKey(const QString &playerId)
{
    QString k = playerId;
    static const QString mpris = QStringLiteral("org.mpris.MediaPlayer2.");
    static const QString tab = QStringLiteral("neco-tab:"); // a browser tab, through the extension
    if (k.startsWith(tab))
        return k.mid(tab.size()).section(QLatin1Char('/'), 0, 0);
    if (k.startsWith(mpris)) {
        static const QRegularExpression instance(QStringLiteral("\\.instance.*$"));
        k = k.mid(mpris.size()).remove(instance);
        k = appAtTheEnd(k) ? k.section(QLatin1Char('.'), -1) : k.section(QLatin1Char('.'), 0, 0); // ("kdeconnect.mpris_01")
    } else {
        // Windows AppUserModelIDs: "Spotify.exe", "Company.Player_hash!Player", "C:\\...\\vlc.exe"
        if (k.contains(QLatin1Char('!'))) {
            const QString program = k.section(QLatin1Char('!'), -1); // (often just "App": then the package says which)
            k = program.compare(QLatin1String("app"), Qt::CaseInsensitive) == 0 ? k.section(QLatin1Char('_'), 0, 0) : program;
        }
        k = k.section(QLatin1Char('\\'), -1);
        if (k.endsWith(QLatin1String(".exe"), Qt::CaseInsensitive))
            k.chop(4);
        else if (appAtTheEnd(k))
            k = k.section(QLatin1Char('.'), -1); // "com.squirrel.TIDAL.TIDAL"
    }
    k = k.toLower();
    static const QHash<QString, QString> aliases = {
        {QStringLiteral("308046b0af4a39cb"), QStringLiteral("firefox")},
        {QStringLiteral("microsoft.zunemusic"), QStringLiteral("mediaplayer")},
        {QStringLiteral("appleinc.applemusicwin"), QStringLiteral("applemusic")},
        {QStringLiteral("google-chrome"), QStringLiteral("chrome")},
        {QStringLiteral("microsoft-edge"), QStringLiteral("msedge")},
        {QStringLiteral("spotifyab.spotifymusic_zpdnekdrzrea0"), QStringLiteral("spotify")},
    };
    return aliases.value(k, k);
}

SourceFilter::Rule SourceFilter::defaultRule(const QString &appKey)
{
    // Unknown apps and browsers: only when it looks like music. Music apps: always.
    return kMusicApps.contains(appKey) ? Always : MusicOnly;
}

bool SourceFilter::isBrowser(const QString &appKey)
{
    return kBrowsers.contains(appKey) || appKey.startsWith(QLatin1String("chrome")) || appKey.startsWith(QLatin1String("firefox"));
}

bool SourceFilter::sameBrowser(const QString &app, const QString &tab)
{
    if (app == tab)
        return true;
    static const QStringList gecko = {QStringLiteral("firefox"), QStringLiteral("librewolf"), QStringLiteral("waterfox"),
                                      QStringLiteral("floorp"), QStringLiteral("zen")};
    if ((gecko.contains(app) || app.startsWith(QLatin1String("firefox"))) != gecko.contains(tab))
        return !isBrowser(tab); // a name never heard of can be anything
    // Many say only what they are made from, to the system or to the extension…
    const QStringList family = {QStringLiteral("firefox"), QStringLiteral("chromium")};
    if (family.contains(app) || family.contains(tab) || !isBrowser(tab))
        return true;
    // …and some pass for Chrome (Vivaldi). These three say their own name on both sides.
    static const QStringList named = {QStringLiteral("brave"), QStringLiteral("msedge"), QStringLiteral("opera")};
    return tab == QLatin1String("chrome") && !named.contains(app);
}

bool SourceFilter::looksLikeMusic(const TrackInfo &t)
{
    const QString host = QUrl(t.url).host().toLower();
    if (!host.isEmpty()) {
        if (hostIn(host, kMusicHosts))
            return true;
        if (hostIn(host, kVideoHosts))
            return false;
    }
    // Music sites and music files come with an album; videos and clips don't.
    if (!t.album.trimmed().isEmpty())
        return true;
    // YouTube's auto-generated music channels: "Artist - Topic".
    return t.artist.endsWith(QLatin1String(" - Topic"));
}

QString SourceFilter::ruleName(Rule r)
{
    return r == Always ? QStringLiteral("always") : r == Never ? QStringLiteral("never") : QStringLiteral("music");
}

SourceFilter::Rule SourceFilter::ruleFromName(const QString &name, Rule fallback)
{
    if (name == QLatin1String("always"))
        return Always;
    if (name == QLatin1String("music"))
        return MusicOnly;
    if (name == QLatin1String("never"))
        return Never;
    return fallback;
}

SourceFilter::Rule SourceFilter::rule(const QString &appKey) const
{
    return m_rules.value(appKey, defaultRule(appKey));
}

void SourceFilter::setRule(const QString &appKey, Rule r)
{
    m_rules.insert(appKey, r);
    QSettings().setValue(QStringLiteral("sources/rules/") + settingsKey(appKey), ruleName(r));
}

bool SourceFilter::allows(const QString &playerId, const TrackInfo &track) const
{
    switch (rule(appKey(playerId))) {
    case Always: return true;
    case Never: return false;
    case MusicOnly: return looksLikeMusic(track);
    }
    return true;
}

void SourceFilter::remember(const QString &appKey, const QString &displayName)
{
    if (appKey.isEmpty() || displayName.isEmpty() || m_seen.value(appKey) == displayName)
        return;
    m_seen.insert(appKey, displayName);
    QSettings().setValue(QStringLiteral("sources/names/") + settingsKey(appKey), displayName);
}
