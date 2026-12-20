#include "browserbridge.h"

#include <QColor>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QClipboard>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRandomGenerator>
#include <QRawFont>
#include <QSettings>
#include <QUrl>
#include <algorithm>
#include <cmath>

#ifdef HAVE_WEBSOCKETS
#include <QWebSocket>
#include <QWebSocketCorsAuthenticator>
#include <QWebSocketServer>
#endif

BrowserBridge *BrowserBridge::s_instance = nullptr;

namespace {
constexpr int kCodeLifetimeMs = 10 * 60 * 1000;
constexpr int kMaxFailedCodes = 5;
constexpr qint64 kMaxMessageBytes = 256 * 1024; // a tab's state is a few hundred bytes
constexpr qint64 kMaxFontBytes = 600 * 1024;    // fonts sent to the sites (base64 grows it by a third)

QString tokenHash(const QString &token)
{
    return QString::fromLatin1(QCryptographicHash::hash(token.toUtf8(), QCryptographicHash::Sha256).toHex());
}

// "Song Title " and "song title" are the same song; so are "A, B" and "A & B" artists.
QString norm(const QString &s)
{
    QString out;
    out.reserve(s.size());
    for (const QChar c : s.normalized(QString::NormalizationForm_KD)) {
        if (c.isLetterOrNumber())
            out += c.toCaseFolded();
    }
    return out;
}

bool allowedOrigin(const QString &origin)
{
    static const QStringList schemes = {QStringLiteral("chrome-extension://"), QStringLiteral("moz-extension://"),
                                        QStringLiteral("safari-web-extension://"), QStringLiteral("extension://")};
    for (const auto &s : schemes) {
        if (origin.startsWith(s) && origin.size() > s.size())
            return true;
    }
    return false;
}

QColor parseColor(const QString &value, const QHash<QString, QString> &autoColors)
{
    if (value.startsWith(QLatin1String("auto:")))
        return QColor(autoColors.value(value.mid(5)));
    return QColor(value);
}

QString css(const QColor &c) { return c.name(QColor::HexRgb); }

QColor mix(const QColor &a, const QColor &b, double t)
{
    return QColor::fromRgbF(float(a.redF() + (b.redF() - a.redF()) * t), float(a.greenF() + (b.greenF() - a.greenF()) * t),
                            float(a.blueF() + (b.blueF() - a.blueF()) * t));
}

double luminance(const QColor &c)
{
    auto lin = [](double v) { return v <= 0.03928 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4); };
    return 0.2126 * lin(c.redF()) + 0.7152 * lin(c.greenF()) + 0.0722 * lin(c.blueF());
}

double contrast(const QColor &a, const QColor &b)
{
    const double la = luminance(a), lb = luminance(b);
    return (std::max(la, lb) + 0.05) / (std::min(la, lb) + 0.05);
}

// The text color, or black/white when it would be hard to read on the background.
QColor readable(const QColor &text, const QColor &bg, double minContrast)
{
    if (text.isValid() && contrast(text, bg) >= minContrast)
        return text;
    return luminance(bg) > 0.35 ? QColor(0x14, 0x14, 0x18) : QColor(Qt::white);
}

// Bundled font family → its file, so a site can be painted with the player's font.
QHash<QString, QString> bundledFonts()
{
    static QHash<QString, QString> map;
    static bool scanned = false;
    if (scanned)
        return map;
    scanned = true;
    QDirIterator it(QStringLiteral(":/fonts"), {QStringLiteral("*.ttf"), QStringLiteral("*.otf")}, QDir::Files);
    QStringList files;
    while (it.hasNext())
        files << it.next();
    files.sort(); // "-Regular" before "-SemiBold", plain names first
    for (const auto &path : std::as_const(files)) {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly) || f.size() > kMaxFontBytes)
            continue;
        const QRawFont raw(f.readAll(), 12);
        if (!raw.isValid())
            continue;
        const QString family = raw.familyName();
        const bool regular = raw.weight() <= 500 && raw.style() == QFont::StyleNormal;
        if (!map.contains(family) || regular)
            map.insert(family, path);
    }
    return map;
}
} // namespace

// The extension's tabs, as players: the app shows and controls them like any other.
class BrowserBridge::TabBackend : public MediaBackend
{
public:
    explicit TabBackend(BrowserBridge *bridge) : MediaBackend(bridge), m_bridge(bridge) {}
    void playPause(const QString &id) override { m_bridge->command(id, QStringLiteral("playpause")); }
    void next(const QString &id) override { m_bridge->command(id, QStringLiteral("next")); }
    void previous(const QString &id) override { m_bridge->command(id, QStringLiteral("previous")); }
    void seek(const QString &id, qint64 ms, qint64, const QString &) override { m_bridge->command(id, QStringLiteral("seek"), ms); }
    void setShuffle(const QString &id, bool on) override { m_bridge->command(id, QStringLiteral("shuffle"), on); }
    void setLoop(const QString &id, const QString &mode) override { m_bridge->command(id, QStringLiteral("repeat"), mode); }
    void setLiked(const QString &id, bool liked) override { m_bridge->command(id, QStringLiteral("like"), liked); }
    void setVolume(const QString &id, double volume) override { m_bridge->command(id, QStringLiteral("volume"), volume); }
    void setMuted(const QString &id, bool muted) override { m_bridge->command(id, QStringLiteral("mute"), muted); }
    void raise(const QString &id) override { m_bridge->command(id, QStringLiteral("raise")); }
    void refreshPosition(const QString &id) override { m_bridge->command(id, QStringLiteral("report")); }

    using MediaBackend::flagsChanged;
    using MediaBackend::playerAdded;
    using MediaBackend::playerRemoved;
    using MediaBackend::positionReported;
    using MediaBackend::statusChanged;
    using MediaBackend::trackChanged;

private:
    BrowserBridge *m_bridge;
};

MediaBackend *BrowserBridge::backend() const { return m_backend; }

QString BrowserBridge::browserKey(const QString &browserName)
{
    QString k = browserName.toLower();
    k.remove(QLatin1Char(' '));
    k.remove(QLatin1Char('/'));
    static const QHash<QString, QString> aliases = {
        {QStringLiteral("googlechrome"), QStringLiteral("chrome")}, {QStringLiteral("microsoftedge"), QStringLiteral("msedge")},
        {QStringLiteral("edge"), QStringLiteral("msedge")},
    };
    k = aliases.value(k, k);
    return k.isEmpty() ? QStringLiteral("browser") : k;
}

BrowserBridge *BrowserBridge::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new BrowserBridge(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

BrowserBridge::BrowserBridge(QObject *parent, int port)
    : QObject(parent)
{
    s_instance = this;
    QSettings s;
    m_enabled = s.value(QStringLiteral("bridge/enabled"), true).toBool();
    m_themeSites = s.value(QStringLiteral("bridge/themeSites"), true).toBool();
    m_port = port >= 0 ? quint16(port) : quint16(s.value(QStringLiteral("bridge/port"), kDefaultPort).toUInt());
    m_codeTimer.setInterval(kCodeLifetimeMs);
    connect(&m_codeTimer, &QTimer::timeout, this, &BrowserBridge::newPairingCode);
    newPairingCode();
    m_backend = new TabBackend(this);
}

void BrowserBridge::activate()
{
    m_active = true;
    if (m_enabled)
        start();
}

BrowserBridge::~BrowserBridge()
{
    stop();
    if (s_instance == this)
        s_instance = nullptr;
}

bool BrowserBridge::available()
{
#ifdef HAVE_WEBSOCKETS
    return true;
#else
    return false;
#endif
}

bool BrowserBridge::listening() const
{
#ifdef HAVE_WEBSOCKETS
    return m_server && m_server->isListening();
#else
    return false;
#endif
}

void BrowserBridge::setEnabled(bool on)
{
    if (on == m_enabled)
        return;
    m_enabled = on;
    QSettings().setValue(QStringLiteral("bridge/enabled"), on);
    if (!on)
        stop();
    else if (m_active)
        start();
    emit enabledChanged();
}

void BrowserBridge::setThemeSites(bool on)
{
    if (on == m_themeSites)
        return;
    m_themeSites = on;
    QSettings().setValue(QStringLiteral("bridge/themeSites"), on);
    for (auto it = m_clients.cbegin(); it != m_clients.cend(); ++it) {
        if (it->paired)
            sendTheme(it.key());
    }
    emit themeSitesChanged();
}

QStringList BrowserBridge::browsers() const
{
    QStringList out;
    for (const auto &c : m_clients) {
        if (c.paired)
            out << (c.browser.isEmpty() ? tr("Browser") : c.browser);
    }
    out.sort();
    return out;
}

int BrowserBridge::pairedCount() const
{
    return QSettings().value(QStringLiteral("bridge/tokens")).toMap().size();
}

void BrowserBridge::newPairingCode()
{
    m_code = QStringLiteral("%1").arg(QRandomGenerator::system()->bounded(1'000'000), 6, 10, QLatin1Char('0'));
    m_codeTimer.start();
    for (auto &c : m_clients)
        c.failedCodes = 0;
    emit pairingCodeChanged();
}

void BrowserBridge::copyPairingCode() const
{
    if (auto *clipboard = QGuiApplication::clipboard())
        clipboard->setText(m_code);
}

void BrowserBridge::forgetBrowsers()
{
    QSettings().remove(QStringLiteral("bridge/tokens"));
    for (auto &c : m_clients)
        c.paired = false;
    const auto sockets = m_clients.keys();
    for (QWebSocket *s : sockets) {
#ifdef HAVE_WEBSOCKETS
        send(s, {{QStringLiteral("t"), QStringLiteral("forgotten")}});
        s->close();
#else
        Q_UNUSED(s)
#endif
    }
    emit pairedChanged();
    emit browsersChanged();
}

QString BrowserBridge::extensionFolder() const
{
    const QString appDir = QCoreApplication::applicationDirPath();
    const QStringList candidates = {
        appDir + QStringLiteral("/extension"),                             // Windows, portable
        appDir + QStringLiteral("/../share/necos-miniplayer/extension"),   // installed on Linux
#ifdef NECO_SOURCE_DIR
        QStringLiteral(NECO_SOURCE_DIR "/extension"),                       // running from the build folder
#endif
    };
    for (const auto &c : candidates) {
        if (QFileInfo::exists(c + QStringLiteral("/manifest.json")))
            return QDir::cleanPath(c);
    }
    return {};
}

void BrowserBridge::openExtensionFolder() const
{
    const QString dir = extensionFolder();
    if (!dir.isEmpty())
        QDesktopServices::openUrl(QUrl::fromLocalFile(dir));
}

const BrowserBridge::Tab *BrowserBridge::match(const TrackInfo &track) const
{
    const QString title = norm(track.title);
    if (title.isEmpty())
        return nullptr;
    const QString artist = norm(track.artist);
    const Tab *best = nullptr;
    for (const auto &t : m_tabs) {
        if (norm(t.title) != title)
            continue;
        const QString a = norm(t.artist);
        if (!artist.isEmpty() && !a.isEmpty() && !a.contains(artist) && !artist.contains(a))
            continue;
        if (!best || (t.playing && !best->playing) || (t.playing == best->playing && t.updatedAt > best->updatedAt))
            best = &t;
    }
    return best;
}

void BrowserBridge::command(const QString &playerId, const QString &action, const QVariant &value)
{
    const auto it = m_tabs.constFind(playerId);
    if (it == m_tabs.cend() || !m_clients.contains(it->socket))
        return;
    send(it->socket, {{QStringLiteral("t"), QStringLiteral("cmd")},
                      {QStringLiteral("tab"), it->tabId},
                      {QStringLiteral("action"), action},
                      {QStringLiteral("value"), QJsonValue::fromVariant(value)}});
}

QString BrowserBridge::tabKey(QWebSocket *socket, const QString &tabId) const
{
    return QStringLiteral("neco-tab:%1/%2/%3").arg(browserKey(m_clients.value(socket).browser), QString::number(quintptr(socket), 16), tabId);
}

void BrowserBridge::removeTab(const QString &key)
{
    if (!m_tabs.remove(key))
        return;
    emit m_backend->playerRemoved(key);
    emit tabsChanged();
}

void BrowserBridge::setTheme(const QJsonObject &theme)
{
    if (theme == m_theme)
        return;
    m_theme = theme;
    for (auto it = m_clients.cbegin(); it != m_clients.cend(); ++it) {
        if (it->paired)
            sendTheme(it.key());
    }
}

QJsonObject BrowserBridge::themeFromSkin(const QJsonObject &skin, const QHash<QString, QString> &autoColors)
{
    const QJsonArray elements = skin.value(QStringLiteral("elements")).toArray();
    if (elements.isEmpty())
        return {};
    // The background: the biggest filled shape. Its gradient gives a second tone.
    QColor bg, bg2;
    double bgArea = 0, radius = 0;
    QColor text, subtext, accent, buttonBg;
    QString font;
    for (const auto &v : elements) {
        const QJsonObject e = v.toObject();
        if (e.value(QStringLiteral("visible")) == QJsonValue(false))
            continue;
        const QString type = e.value(QStringLiteral("type")).toString();
        const QJsonObject p = e.value(QStringLiteral("props")).toObject();
        if (type == QLatin1String("frame")) {
            const QString fill = p.value(QStringLiteral("fillType")).toString(QStringLiteral("solid"));
            if (fill == QLatin1String("none") || fill == QLatin1String("image"))
                continue;
            QColor c = parseColor(p.value(QStringLiteral("fill")).toString(), autoColors);
            if (fill == QLatin1String("cover"))
                c = QColor(autoColors.value(QStringLiteral("dark")));
            const double area = e.value(QStringLiteral("w")).toDouble() * e.value(QStringLiteral("h")).toDouble();
            if (!c.isValid() || c.alphaF() < 0.5 || area <= bgArea)
                continue;
            bgArea = area;
            bg = c;
            const QColor c2 = parseColor(p.value(QStringLiteral("fill2")).toString(), autoColors);
            bg2 = fill != QLatin1String("solid") && c2.isValid() && c2.alphaF() >= 0.5 ? c2 : c;
            radius = p.value(QStringLiteral("radius")).toDouble();
        } else if (type == QLatin1String("text")) {
            const QColor c = parseColor(p.value(QStringLiteral("color")).toString(), autoColors);
            if (!text.isValid()) {
                text = c;
                font = p.value(QStringLiteral("font")).toString();
            } else if (!subtext.isValid()) {
                subtext = c;
            }
        } else if (type == QLatin1String("progress") && !accent.isValid()) {
            accent = parseColor(p.value(QStringLiteral("color")).toString(), autoColors);
        } else if (type == QLatin1String("button") && !buttonBg.isValid()) {
            const QColor c = parseColor(p.value(QStringLiteral("bg")).toString(), autoColors);
            if (c.isValid() && c.alphaF() >= 0.5)
                buttonBg = c;
        }
    }
    if (!bg.isValid())
        return {};
    bg.setAlphaF(1);
    bg2.setAlphaF(1);
    if (!accent.isValid() || accent.alphaF() < 0.3)
        accent = buttonBg.isValid() ? buttonBg : text;
    accent.setAlphaF(1);
    // A whole site in the player's colors: the base a touch darker (or lighter) than the player
    // so cards stand out, and texts always readable.
    const bool dark = luminance(bg) < 0.25;
    const QColor base = dark ? mix(bg, Qt::black, 0.35) : mix(bg, Qt::white, 0.25);
    const QColor fg = readable(text, base, 4.5);
    const QColor sub = readable(subtext.isValid() ? subtext : mix(fg, base, 0.35), base, 3.0);
    const QColor accentOnBase = contrast(accent, base) >= 2.0 ? accent : fg;

    QJsonObject theme{
        {QStringLiteral("name"), skin.value(QStringLiteral("meta")).toObject().value(QStringLiteral("name")).toString()},
        {QStringLiteral("dark"), dark},
        {QStringLiteral("base"), css(base)},
        {QStringLiteral("bg"), css(bg)},
        {QStringLiteral("bg2"), css(bg2)},
        {QStringLiteral("surface"), css(mix(bg, fg, 0.06))},
        {QStringLiteral("highlight"), css(mix(bg, fg, 0.14))},
        {QStringLiteral("press"), css(mix(bg, fg, 0.20))},
        {QStringLiteral("text"), css(fg)},
        {QStringLiteral("subtext"), css(sub)},
        {QStringLiteral("accent"), css(accentOnBase)},
        {QStringLiteral("accentText"), css(readable(QColor(), accentOnBase, 4.5))},
        {QStringLiteral("radius"), std::clamp(radius, 0.0, 24.0)},
    };
    if (!font.isEmpty()) {
        theme.insert(QStringLiteral("font"), font);
        const QString file = bundledFonts().value(font);
        QFile f(file);
        if (!file.isEmpty() && f.open(QIODevice::ReadOnly))
            theme.insert(QStringLiteral("fontData"), QString::fromLatin1(f.readAll().toBase64()));
    }
    return theme;
}

// -----------------------------------------------------------------------------------------------
// The WebSocket server

#ifdef HAVE_WEBSOCKETS

void BrowserBridge::start()
{
    if (m_server)
        return;
    m_server = new QWebSocketServer(QStringLiteral("necos-miniplayer"), QWebSocketServer::NonSecureMode, this);
    // Only browser extensions: a page on some website can open a WebSocket to 127.0.0.1 too, but
    // its Origin is the site's and can't be changed by its scripts.
    connect(m_server, &QWebSocketServer::originAuthenticationRequired, this, [](QWebSocketCorsAuthenticator *auth) {
        auth->setAllowed(allowedOrigin(auth->origin()));
    });
    connect(m_server, &QWebSocketServer::newConnection, this, &BrowserBridge::onConnection);
    m_portBusy = !m_server->listen(QHostAddress::LocalHost, m_port);
    if (m_portBusy)
        qWarning("Browser extension bridge: can't listen on 127.0.0.1:%d (%s)", int(m_port), qPrintable(m_server->errorString()));
    else
        m_port = m_server->serverPort();
    emit listeningChanged();
}

void BrowserBridge::stop()
{
    if (!m_server)
        return;
    const auto sockets = m_clients.keys();
    for (QWebSocket *s : sockets) {
        s->disconnect(this);
        s->close();
        s->deleteLater();
    }
    m_clients.clear();
    for (const auto &key : m_tabs.keys())
        removeTab(key);
    m_server->close();
    m_server->deleteLater();
    m_server = nullptr;
    m_portBusy = false;
    emit listeningChanged();
    emit browsersChanged();
}

void BrowserBridge::onConnection()
{
    while (QWebSocket *socket = m_server->nextPendingConnection()) {
        // Belt and braces: the server already refused other origins.
        if (!allowedOrigin(socket->origin())) {
            socket->abort();
            socket->deleteLater();
            continue;
        }
        socket->setMaxAllowedIncomingMessageSize(kMaxMessageBytes);
        socket->setParent(this);
        m_clients.insert(socket, Client{socket, {}, false, 0});
        connect(socket, &QWebSocket::textMessageReceived, this, [this, socket](const QString &text) { onMessage(socket, text); });
        connect(socket, &QWebSocket::disconnected, this, [this, socket] { onGone(socket); });
    }
}

void BrowserBridge::onGone(QWebSocket *socket)
{
    const auto it = m_clients.find(socket);
    if (it == m_clients.end())
        return;
    const bool paired = it->paired;
    m_clients.erase(it);
    for (const auto &t : m_tabs.values()) {
        if (t.socket == socket)
            removeTab(t.key);
    }
    socket->deleteLater();
    if (paired)
        emit browsersChanged();
}

void BrowserBridge::send(QWebSocket *socket, const QJsonObject &msg) const
{
    if (socket)
        socket->sendTextMessage(QString::fromUtf8(QJsonDocument(msg).toJson(QJsonDocument::Compact)));
}

#else // no Qt WebSockets: the bridge is off, players work as before

void BrowserBridge::start() { qInfo("Browser extension bridge: built without Qt WebSockets"); }
void BrowserBridge::stop() {}
void BrowserBridge::onConnection() {}
void BrowserBridge::onGone(QWebSocket *) {}
void BrowserBridge::send(QWebSocket *, const QJsonObject &) const {}

#endif

void BrowserBridge::sendTheme(QWebSocket *socket) const
{
    send(socket, {{QStringLiteral("t"), QStringLiteral("theme")},
                  {QStringLiteral("on"), m_themeSites && !m_theme.isEmpty()},
                  {QStringLiteral("theme"), m_themeSites ? m_theme : QJsonObject()}});
}

bool BrowserBridge::tokenKnown(const QString &token) const
{
    return token.size() >= 32 && QSettings().value(QStringLiteral("bridge/tokens")).toMap().contains(tokenHash(token));
}

QString BrowserBridge::issueToken(const QString &browser)
{
    QByteArray raw(32, Qt::Uninitialized);
    QRandomGenerator::system()->fillRange(reinterpret_cast<quint32 *>(raw.data()), raw.size() / 4);
    const QString token = QString::fromLatin1(raw.toHex());
    QSettings s;
    auto tokens = s.value(QStringLiteral("bridge/tokens")).toMap();
    tokens.insert(tokenHash(token), browser);
    s.setValue(QStringLiteral("bridge/tokens"), tokens);
    emit pairedChanged();
    return token;
}

void BrowserBridge::onMessage(QWebSocket *socket, const QString &text)
{
    auto it = m_clients.find(socket);
    if (it == m_clients.end())
        return;
    const QJsonObject msg = QJsonDocument::fromJson(text.toUtf8()).object();
    const QString type = msg.value(QStringLiteral("t")).toString();
    const QString browser = msg.value(QStringLiteral("browser")).toString().left(40);

    if (type == QLatin1String("hello")) {
        it->browser = browser;
        const bool paired = tokenKnown(msg.value(QStringLiteral("token")).toString());
        const bool was = it->paired;
        it->paired = paired;
        send(socket, {{QStringLiteral("t"), QStringLiteral("welcome")},
                      {QStringLiteral("paired"), paired},
                      {QStringLiteral("app"), QStringLiteral(PROJECT_VERSION)}});
        if (paired) {
            sendTheme(socket);
            if (!was)
                emit browsersChanged();
        }
        return;
    }
    if (type == QLatin1String("pair")) {
        const QString code = msg.value(QStringLiteral("code")).toString().trimmed();
        if (it->failedCodes >= kMaxFailedCodes || code.isEmpty() || code != m_code) {
            // Too many guesses: a new code, so a million codes can't be tried one by one.
            if (++it->failedCodes >= kMaxFailedCodes)
                newPairingCode();
            send(socket, {{QStringLiteral("t"), QStringLiteral("pair-failed")}});
            return;
        }
        it->browser = browser;
        it->paired = true;
        send(socket, {{QStringLiteral("t"), QStringLiteral("paired")}, {QStringLiteral("token"), issueToken(browser)}});
        newPairingCode(); // each code pairs once
        sendTheme(socket);
        emit browsersChanged();
        return;
    }
    if (!it->paired)
        return;
    if (type == QLatin1String("tab")) {
        updateTab(socket, msg);
    } else if (type == QLatin1String("gone")) {
        removeTab(tabKey(socket, msg.value(QStringLiteral("tab")).toVariant().toString()));
    }
}

void BrowserBridge::updateTab(QWebSocket *socket, const QJsonObject &msg)
{
    const QString id = msg.value(QStringLiteral("tab")).toVariant().toString().left(40);
    if (id.isEmpty())
        return;
    Tab t;
    t.key = tabKey(socket, id);
    t.socket = socket;
    t.tabId = id;
    t.site = msg.value(QStringLiteral("site")).toString().left(40);
    t.title = msg.value(QStringLiteral("title")).toString().left(500);
    t.artist = msg.value(QStringLiteral("artist")).toString().left(500);
    t.album = msg.value(QStringLiteral("album")).toString().left(500);
    const QString art = msg.value(QStringLiteral("art")).toString();
    if (art.startsWith(QLatin1String("https://")) && art.size() < 2048)
        t.art = art;
    const QString url = msg.value(QStringLiteral("url")).toString();
    if (url.startsWith(QLatin1String("https://")) && url.size() < 2048)
        t.url = url;
    t.playing = msg.value(QStringLiteral("playing")).toBool();
    if (msg.value(QStringLiteral("position")).isDouble())
        t.positionMs = qMax<qint64>(0, qint64(msg.value(QStringLiteral("position")).toDouble()));
    t.lengthMs = qMax<qint64>(0, qint64(msg.value(QStringLiteral("length")).toDouble()));
    t.canSeek = msg.value(QStringLiteral("canSeek")).toBool();
    t.updatedAt = QDateTime::currentMSecsSinceEpoch();
    if (msg.value(QStringLiteral("shuffle")).isBool())
        t.shuffle = msg.value(QStringLiteral("shuffle")).toBool();
    const QString repeat = msg.value(QStringLiteral("repeat")).toString();
    if (repeat == QLatin1String("None") || repeat == QLatin1String("Playlist") || repeat == QLatin1String("Track"))
        t.repeat = repeat;
    if (msg.value(QStringLiteral("liked")).isBool())
        t.liked = msg.value(QStringLiteral("liked")).toBool();
    if (msg.value(QStringLiteral("volume")).isDouble())
        t.volume = std::clamp(msg.value(QStringLiteral("volume")).toDouble(), 0.0, 1.0);
    t.muted = msg.value(QStringLiteral("muted")).toBool();
    if (t.title.isEmpty()) {
        removeTab(t.key);
        return;
    }

    const auto old = m_tabs.constFind(t.key);
    const bool isNew = old == m_tabs.cend();
    const bool trackSame = !isNew && old->title == t.title && old->artist == t.artist && old->album == t.album
                           && old->art == t.art && old->lengthMs == t.lengthMs && old->url == t.url;
    const bool flagsSame = !isNew && old->shuffle == t.shuffle && old->repeat == t.repeat && old->liked == t.liked
                           && old->canSeek == t.canSeek && old->volume == t.volume && old->muted == t.muted;
    const bool playingSame = !isNew && old->playing == t.playing;
    const bool matchSame = trackSame && playingSame;
    m_tabs.insert(t.key, t);

    static const QHash<QString, QString> siteNames = {
        {QStringLiteral("spotify"), QStringLiteral("Spotify")}, {QStringLiteral("ytmusic"), QStringLiteral("YouTube Music")},
        {QStringLiteral("youtube"), QStringLiteral("YouTube")}, {QStringLiteral("soundcloud"), QStringLiteral("SoundCloud")},
        {QStringLiteral("deezer"), QStringLiteral("Deezer")}, {QStringLiteral("applemusic"), QStringLiteral("Apple Music")},
        {QStringLiteral("tidal"), QStringLiteral("Tidal")},
    };
    if (isNew) {
        const QString browser = m_clients.value(socket).browser;
        const QString site = siteNames.value(t.site, t.site);
        emit m_backend->playerAdded(t.key, browser.isEmpty() ? site : QStringLiteral("%1 (%2)").arg(site, browser));
    }
    if (!trackSame) {
        TrackInfo info;
        info.title = t.title;
        info.artist = t.artist;
        info.album = t.album;
        info.artUrl = t.art;
        info.url = t.url;
        info.lengthMs = t.lengthMs;
        emit m_backend->trackChanged(t.key, info);
    }
    if (!flagsSame) {
        PlayerFlags f;
        f.shuffle = t.shuffle.value_or(false);
        f.canShuffle = t.shuffle.has_value();
        f.loop = t.repeat.isEmpty() ? QStringLiteral("None") : t.repeat;
        f.canLoop = !t.repeat.isEmpty();
        f.liked = t.liked ? int(*t.liked) : -1;
        f.canSeek = t.canSeek;
        f.canVolume = t.volume >= 0;
        f.volume = t.volume >= 0 ? t.volume : 1.0;
        f.muted = t.muted;
        emit m_backend->flagsChanged(t.key, f);
    }
    if (!playingSame)
        emit m_backend->statusChanged(t.key, t.playing ? QStringLiteral("Playing") : QStringLiteral("Paused"));
    if (t.positionMs >= 0)
        emit m_backend->positionReported(t.key, t.positionMs, 0);
    if (!matchSame)
        emit tabsChanged();
}
