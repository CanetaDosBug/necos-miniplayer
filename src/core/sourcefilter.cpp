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

const QString kMpris = QStringLiteral("org.mpris.MediaPlayer2.");

// Names that start like a web address read backwards ("io.bassi.Amberol") end with the app's own,
// or with a word for any app and its own before that ("tv.plex.desktop"). Other names: nothing.
QString appAtTheEnd(const QString &name)
{
    static const QStringList anyApp = {QStringLiteral("app"), QStringLiteral("desktop"), QStringLiteral("client"), QStringLiteral("player")};
    const QStringList parts = name.split(QLatin1Char('.'));
    if (parts.size() < 3 || parts.first().size() > 4)
        return {};
    return parts.at(parts.size() - (anyApp.contains(parts.last(), Qt::CaseInsensitive) ? 2 : 1));
}

// The part of a player's name that says which program it is, as it is written there.
QString programName(const QString &playerId)
{
    QString k = playerId;
    if (k.startsWith(kMpris)) {
        static const QRegularExpression instance(QStringLiteral("\\.instance.*$"));
        k = k.mid(kMpris.size()).remove(instance);
        const QString app = appAtTheEnd(k);
        return app.isEmpty() ? k.section(QLatin1Char('.'), 0, 0) : app; // ("kdeconnect.mpris_01")
    }
    // Windows AppUserModelIDs: "Spotify.exe", "Company.Player_hash!Player", "C:\\...\\vlc.exe"
    if (k.contains(QLatin1Char('!'))) {
        QString program = k.section(QLatin1Char('!'), -1); // (often just "App": then the package says which)
        if (program.compare(QLatin1String("app"), Qt::CaseInsensitive) == 0)
            program = k.section(QLatin1Char('_'), 0, 0);
        else if (program.endsWith(QLatin1String(".Music"), Qt::CaseInsensitive))
            program.chop(6); // "Deezer.Music"
        return program.section(QLatin1Char('.'), -1);
    }
    k = k.section(QLatin1Char('\\'), -1);
    if (k.endsWith(QLatin1String(".exe"), Qt::CaseInsensitive))
        return k.chopped(4);
    // Browsers add the user's or the profile's name to theirs: "Brave.LKJH…", "Chrome.UserData.Profile1".
    if (const QString first = k.section(QLatin1Char('.'), 0, 0); SourceFilter::isBrowser(first.toLower()))
        return first;
    const QString app = appAtTheEnd(k); // "com.squirrel.TIDAL.TIDAL"
    return app.isEmpty() ? k : app;
}

// What version 1.4 called it: names in several parts went by their first ("io"), and the apps of the
// Store that don't say theirs were all "app".
QString nameIn14(const QString &playerId)
{
    QString k = playerId;
    if (k.startsWith(kMpris))
        return k.mid(kMpris.size()).section(QLatin1Char('.'), 0, 0).toLower();
    k = k.section(QLatin1Char('!'), -1).section(QLatin1Char('\\'), -1).toLower();
    return k.endsWith(QLatin1String(".exe")) ? k.chopped(4) : k;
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
    static const QString tab = QStringLiteral("neco-tab:"); // a browser tab, through the extension
    if (playerId.startsWith(tab))
        return playerId.mid(tab.size()).section(QLatin1Char('/'), 0, 0);
    const QString k = programName(playerId).toLower();
    // Firefox, and the browsers made from it, give Windows a number for a name.
    static const QRegularExpression number(QStringLiteral("^[0-9a-f]{16}$"));
    if (number.match(k).hasMatch())
        return QStringLiteral("firefox");
    if (k.startsWith(QLatin1String("operasoftware.")))
        return QStringLiteral("opera");
    static const QHash<QString, QString> aliases = {
        {QStringLiteral("zunemusic"), QStringLiteral("mediaplayer")},
        {QStringLiteral("microsoft.media.player"), QStringLiteral("mediaplayer")},
        {QStringLiteral("applemusicwin"), QStringLiteral("applemusic")},
        {QStringLiteral("google-chrome"), QStringLiteral("chrome")},
        {QStringLiteral("microsoft-edge"), QStringLiteral("msedge")},
        {QStringLiteral("spotifyab.spotifymusic_zpdnekdrzrea0"), QStringLiteral("spotify")},
    };
    return aliases.value(k, k);
}

QString SourceFilter::displayName(const QString &playerId)
{
    static const QHash<QString, QString> known = {
        {QStringLiteral("msedge"), QStringLiteral("Edge")},
        {QStringLiteral("vlc"), QStringLiteral("VLC")},
        {QStringLiteral("mediaplayer"), QStringLiteral("Media Player")},
        {QStringLiteral("applemusic"), QStringLiteral("Apple Music")},
        {QStringLiteral("amazonmusic"), QStringLiteral("Amazon Music")},
        {QStringLiteral("firefox"), QStringLiteral("Firefox")},
        {QStringLiteral("opera"), QStringLiteral("Opera")},
        {QStringLiteral("spotify"), QStringLiteral("Spotify")},
    };
    if (const auto it = known.constFind(appKey(playerId)); it != known.constEnd())
        return it.value();
    QString name = programName(playerId);
    if (name.isEmpty())
        return QStringLiteral("Media");
    name[0] = name[0].toUpper();
    return name;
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

bool SourceFilter::runs(const QString &appKey, const QString &program)
{
    const QString other = SourceFilter::appKey(program + QStringLiteral(".exe"));
    if (other == appKey)
        return !appKey.isEmpty();
    if (isBrowser(appKey)) // ("firefox" can be one made from it; "msedgewebview2" is other programs', not Edge)
        return appKey == QLatin1String("firefox") && isBrowser(other) && sameBrowser(appKey, other);
    static const QRegularExpression signs(QStringLiteral("[^\\p{L}\\p{N}]"));
    const QString a = QString(appKey).remove(signs), b = QString(other).remove(signs);
    return qMin(a.size(), b.size()) >= 4 && (a.startsWith(b) || b.startsWith(a));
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

QString SourceFilter::remember(const QString &playerId, const QString &displayName)
{
    const QString key = appKey(playerId);
    if (key.isEmpty() || displayName.isEmpty())
        return {};
    QString former = nameIn14(playerId);
    const bool mpris = playerId.startsWith(kMpris);
    // On Linux the start of its address stands for an app until it says its name a moment later.
    if (mpris && displayName == playerId.mid(kMpris.size()).section(QLatin1Char('.'), 0, 0) && (former != key || m_seen.contains(key)))
        return {};
    // An app that had another name in version 1.4 takes what was chosen for it with it, once. "io"
    // belonged to the one it was last seen as; "app" to every app called that.
    const bool everyone = former == QLatin1String("app");
    const bool known = mpris ? m_seen.value(former) == displayName : everyone || m_seen.contains(former);
    if (former == key || !known || (everyone && m_seen.contains(key))) {
        former.clear();
    } else {
        // (another profile of the same browser may have come first: its rule stays)
        if (m_rules.contains(former) && !m_rules.contains(key) && !m_seen.contains(key))
            setRule(key, m_rules.value(former));
        QSettings s;
        m_seen.remove(former);
        s.remove(QStringLiteral("sources/names/") + settingsKey(former));
        if (!everyone) {
            m_rules.remove(former);
            s.remove(QStringLiteral("sources/rules/") + settingsKey(former));
        }
    }
    if (m_seen.value(key) != displayName) {
        m_seen.insert(key, displayName);
        QSettings().setValue(QStringLiteral("sources/names/") + settingsKey(key), displayName);
    }
    return former;
}
