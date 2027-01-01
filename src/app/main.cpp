#include "appinfo.h"
#include "audioanalyzer.h"
#include "autoswitch.h"
#include "browserbridge.h"
#include "localization.h"
#include "lyrics.h"
#include "mediacontroller.h"
#include "overlaycontroller.h"
#include "singleinstance.h"
#include "skinmanager.h"
#include "streamshare.h"
#include "updatechecker.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QDir>
#include <QDirIterator>
#include <QEventLoop>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QIcon>
#include <QImage>
#include <QImageReader>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QMessageBox>
#include <QPalette>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QResource>
#include <QSGRendererInterface>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <QtQml/QQmlExtensionPlugin>
#include <cstdio>
#include <functional>
#include <iterator>
#include <memory>
#ifdef Q_OS_WIN
#include <windows.h>
#endif
#ifdef Q_OS_LINUX
#include <QSocketNotifier>
#include <csignal>
#include <fcntl.h>
#include <unistd.h>
#endif

Q_IMPORT_QML_PLUGIN(NecosPlugin)

namespace {
#ifdef Q_OS_LINUX
int s_signalPipe[2];

// Logging out (or `kill`) ends the app the way Quit does: what it still had to save is saved, and
// the song leaves the files for OBS. A second signal ends it on the spot.
void quitOnSignals(QCoreApplication *app)
{
    if (::pipe2(s_signalPipe, O_CLOEXEC | O_NONBLOCK) != 0)
        return;
    auto *notifier = new QSocketNotifier(s_signalPipe[0], QSocketNotifier::Read, app);
    QObject::connect(notifier, &QSocketNotifier::activated, app, [] { QCoreApplication::exit(0); });
    struct sigaction action = {};
    action.sa_handler = [](int) {
        const char one = 1;
        [[maybe_unused]] const auto written = ::write(s_signalPipe[1], &one, 1);
    };
    sigemptyset(&action.sa_mask);
    action.sa_flags = SA_RESTART | SA_RESETHAND;
    for (const int signal : {SIGTERM, SIGINT, SIGHUP})
        ::sigaction(signal, &action, nullptr);
}
#endif

// The colors of qml/ui/Theme.qml, for what Qt draws by itself: the player's menu, message boxes.
void applyPalette()
{
#ifdef Q_OS_WIN
    // Windows' own style leaves parts of them in the system's light colors, under these pale letters.
    QApplication::setStyle(QStringLiteral("Fusion"));
#endif
    QPalette p;
    const QColor window(0x1c, 0x1b, 0x1a), base(0x20, 0x1f, 0x1e), panel(0x25, 0x24, 0x22);
    const QColor text(0xf5, 0xf1, 0xe9), dim(0xbe, 0xb9, 0xaf), off(0xaa, 0xa5, 0x9c), accent(0xff, 0xb8, 0x87);
    p.setColor(QPalette::Window, window);
    p.setColor(QPalette::WindowText, text);
    p.setColor(QPalette::Base, base);
    p.setColor(QPalette::AlternateBase, panel);
    p.setColor(QPalette::Button, panel);
    p.setColor(QPalette::ButtonText, text);
    p.setColor(QPalette::Text, text);
    p.setColor(QPalette::BrightText, Qt::white);
    p.setColor(QPalette::PlaceholderText, dim);
    p.setColor(QPalette::ToolTipBase, panel);
    p.setColor(QPalette::ToolTipText, text);
    p.setColor(QPalette::Highlight, accent);
    p.setColor(QPalette::Accent, accent);
    p.setColor(QPalette::HighlightedText, QColor(0x30, 0x1b, 0x0f));
    p.setColor(QPalette::Link, accent);
    p.setColor(QPalette::Light, QColor(0x4b, 0x49, 0x46));
    p.setColor(QPalette::Midlight, QColor(0x37, 0x36, 0x33));
    p.setColor(QPalette::Mid, QColor(0x30, 0x2f, 0x2d));
    p.setColor(QPalette::Dark, QColor(0x16, 0x15, 0x14));
    p.setColor(QPalette::Shadow, Qt::black);
    for (auto role : {QPalette::Text, QPalette::ButtonText, QPalette::WindowText})
        p.setColor(QPalette::Disabled, role, off);
    QApplication::setPalette(p);
}

// Bundled fonts (OFL): templates look the same on every system.
void loadBundledFonts()
{
    QDirIterator it(QStringLiteral(":/fonts"), {QStringLiteral("*.ttf"), QStringLiteral("*.otf")}, QDir::Files);
    while (it.hasNext()) {
        const QResource font(it.next());
        QFontDatabase::addApplicationFontFromData(font.compressionAlgorithm() == QResource::NoCompression
            ? QByteArray::fromRawData(reinterpret_cast<const char *>(font.data()), font.size()) : font.uncompressedData());
    }
    // Typefaces of 1.4 and before that left: players made with them get the closest one.
    const std::pair<const char *, const char *> gone[] = {
        {"Fantasque Sans Mono", "Adwaita Mono"}, {"Noto Serif", "Libre Caslon Text"}, {"Fredoka", "Manrope"}, {"Quicksand", "Manrope"},
        {"Pacifico", "Comic Neue"}, {"Orbitron", "Libre Franklin"}, {"Press Start 2P", "Departure Mono"}};
    for (const auto &[old, now] : gone)
        QFont::insertSubstitution(QString::fromLatin1(old), QString::fromLatin1(now));
    // A substitute also lends the letters a font doesn't have. Japanese, Korean and Chinese on a pixel
    // display are made of dots too; Russian and Greek keep the looks of the face they stand in for.
    const std::pair<const char *, const char *> lends[] = {
        {"Departure Mono", "Neco Pixel"}, {"Bedstead", "Neco Pixel"}, {"VT323", "Neco Pixel"}, {"Press Start 2P", "Neco Pixel"},
        {"League Gothic", "Adwaita Sans"}, {"Selawik", "Adwaita Sans"}, {"Libre Franklin", "Adwaita Sans"},
        {"Libre Caslon Text", "Georgia"}, {"Noto Serif Display", "Georgia"}, // (Windows has these)
        {"Courier Prime", "Courier New"}, {"Comic Neue", "Comic Sans MS"}};
    for (const auto &[face, other] : lends)
        QFont::insertSubstitution(QString::fromLatin1(face), QString::fromLatin1(other));
}

// A Wayland window can only stay above the others through the layer-shell protocol. Where it is
// missing (GNOME, or a build without LayerShellQt) the player runs through XWayland instead,
// where "always on top" works. NECO_NATIVE_WAYLAND=1 turns this off.
void pickPlatform()
{
#ifdef Q_OS_LINUX
    if (qEnvironmentVariableIsSet("QT_QPA_PLATFORM") || qEnvironmentVariableIsSet("NECO_NATIVE_WAYLAND"))
        return;
    if (qEnvironmentVariable("XDG_SESSION_TYPE") != QLatin1String("wayland") || !qEnvironmentVariableIsSet("DISPLAY"))
        return;
#ifdef HAVE_LAYERSHELL
    const QString desktop = qEnvironmentVariable("XDG_CURRENT_DESKTOP");
    if (!desktop.contains(QLatin1String("GNOME"), Qt::CaseInsensitive))
        return;
#endif
    qputenv("QT_QPA_PLATFORM", "xcb");
#endif
}

// The AppImage carries no dialogs of KDE's or GNOME's, and Qt's own one for files is a bare list of
// names: the desktop shows its own (with its places and previews) where it has a service for that.
void pickDialogs()
{
#ifdef Q_OS_LINUX
    const QString mount = qEnvironmentVariable("APPDIR"), theme = qEnvironmentVariable("QT_QPA_PLATFORMTHEME");
    if (mount.isEmpty() || !QFile::symLinkTarget(QStringLiteral("/proc/self/exe")).startsWith(mount + QLatin1Char('/')))
        return;
    if (!theme.isEmpty() && theme != QLatin1String("gtk2")) // (its start script says gtk2 on GNOME, which isn't in it)
        return;
    const QStringList folders = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, QStringLiteral("xdg-desktop-portal/portals"), QStandardPaths::LocateDirectory);
    for (const QString &folder : folders) {
        for (const QFileInfo &fi : QDir(folder).entryInfoList({QStringLiteral("*.portal")}, QDir::Files)) {
            QFile f(fi.filePath());
            if (f.open(QIODevice::ReadOnly) && f.readAll().contains("org.freedesktop.impl.portal.FileChooser")) {
                qputenv("QT_QPA_PLATFORMTHEME", "xdgdesktopportal");
                return;
            }
        }
    }
#endif
}

void print(const QString &s) { std::fputs(qPrintable(s + QLatin1Char('\n')), stdout); }

int diagnose(MediaController &media, SkinManager &skins, OverlayController &overlay)
{
    print(QStringLiteral("Neco's Miniplayer %1 (Qt %2)").arg(QCoreApplication::applicationVersion(), QString::fromLatin1(qVersion())));
    print(QStringLiteral("Platform: %1").arg(QGuiApplication::platformName()));
#ifdef HAVE_LAYERSHELL
    print(QStringLiteral("Always-on-top overlay (layer-shell): available"));
#else
    print(QStringLiteral("Always-on-top overlay (layer-shell): not built in"));
#endif
    for (const auto *s : QGuiApplication::screens())
        print(QStringLiteral("Monitor %1: %2,%3 %4x%5 @%6x").arg(s->name()).arg(s->geometry().x()).arg(s->geometry().y())
                  .arg(s->geometry().width()).arg(s->geometry().height()).arg(s->devicePixelRatio()));
    print(QStringLiteral("Players folder: %1").arg(skins.skinsFolder()));
    print(QStringLiteral("Players: %1 (active: %2)").arg(skins.listSkins().size()).arg(skins.activeSkinId()));
    print(QStringLiteral("Global shortcut: %1").arg(overlay.shortcutSupported() ? overlay.toggleShortcut() : QStringLiteral("not supported here")));

    media.refreshSystemVolume();
    QEventLoop loop; // give asynchronous answers (D-Bus, volume) time to arrive
    QTimer::singleShot(900, &loop, &QEventLoop::quit);
    loop.exec();
    const auto ids = media.players(), names = media.playerNames();
    print(QStringLiteral("Music apps found: %1").arg(ids.size()));
    for (int i = 0; i < ids.size(); ++i)
        print(QStringLiteral("  • %1  (%2)%3").arg(names.value(i), ids[i], ids[i] == media.activePlayer() ? QStringLiteral("  ← active") : QString()));
    if (media.available())
        print(QStringLiteral("Now playing: \"%1\" — %2  [%3]").arg(media.title(), media.artist(), media.playing() ? QStringLiteral("playing") : QStringLiteral("paused")));

    const auto probe = AudioAnalyzer::probe(700);
    if (probe.value(QStringLiteral("ok")).toBool())
        print(QStringLiteral("Audio capture (%1): ok — peak %2, rms %3")
                  .arg(probe.value(QStringLiteral("source")).toString())
                  .arg(probe.value(QStringLiteral("peak")).toDouble(), 0, 'f', 3)
                  .arg(probe.value(QStringLiteral("rms")).toDouble(), 0, 'f', 4));
    else
        print(QStringLiteral("Audio capture: FAILED — %1").arg(probe.value(QStringLiteral("error")).toString()));
    print(QStringLiteral("System volume: %1%").arg(qRound(media.systemVolume() * 100)));
    return 0;
}

// Hands the requests over to the player that is already running. false = nobody answered.
bool sendToRunningPlayer(const QString &socketName, QStringList messages)
{
    QLocalSocket probe;
    probe.connectToServer(socketName);
    if (!probe.waitForConnected(1000))
        return false;
    // You clicked on this launch, so it is this one that may put a window in front of the others:
    // it lets the running player do it.
#ifdef Q_OS_WIN
    AllowSetForegroundWindow(ASFW_ANY);
#else
    if (const QString token = qEnvironmentVariable("XDG_ACTIVATION_TOKEN"); !token.isEmpty())
        messages.prepend(QStringLiteral("token:") + token);
#endif
    probe.write(messages.join(QLatin1Char('\n')).toUtf8() + '\n');
    probe.waitForBytesWritten(500);
    probe.disconnectFromServer();
    return true;
}

// A window that has not drawn yet comes out white (or fully transparent), and none of ours ever is.
bool notDrawnYet(const QImage &img)
{
    if (img.isNull() || img.width() < 200 || img.height() < 200)
        return true;
    int blank = 0, total = 0;
    for (int y = img.height() / 20; y < img.height(); y += img.height() / 10) {
        for (int x = img.width() / 20; x < img.width(); x += img.width() / 10) {
            ++total;
            const QRgb px = img.pixel(x, y);
            if (qAlpha(px) == 0 || (px & 0xffffff) == 0xffffff)
                ++blank;
        }
    }
    return blank * 2 > total;
}
} // namespace

int main(int argc, char *argv[])
{
#ifdef Q_OS_WIN
    // A GUI app has no console: print --help, --diagnose and --render output to the terminal that
    // started it, if any.
    if (argc > 1 && AttachConsole(ATTACH_PARENT_PROCESS)) {
        std::freopen("CONOUT$", "w", stdout);
        std::freopen("CONOUT$", "w", stderr);
    }
#endif
    pickPlatform();
    pickDialogs();
    // The HTML/CSS element uses Qt WebEngine (loaded only if a player uses it); it needs shared contexts.
    QCoreApplication::setAttribute(Qt::AA_ShareOpenGLContexts);
    QQuickWindow::setDefaultAlphaBuffer(true);
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("necos-miniplayer"));
    app.setApplicationName(QStringLiteral("necos-miniplayer"));
    app.setApplicationDisplayName(QStringLiteral("Neco's Miniplayer"));
    app.setApplicationVersion(QStringLiteral(PROJECT_VERSION));
    app.setDesktopFileName(QStringLiteral("necos-miniplayer"));
    QIcon appIcon;
    for (int size : {16, 22, 24, 32, 48, 64, 128, 256, 512})
        appIcon.addFile(QStringLiteral(":/icons/necos-miniplayer-%1.png").arg(size), QSize(size, size));
    // By its name where it is installed: sent as pictures, its edges come out broken on KDE
    // (Qt 6.12 with KWin 6.8).
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("necos-miniplayer"), appIcon));
    app.setQuitOnLastWindowClosed(false);
    QQuickStyle::setStyle(QStringLiteral("Fusion"));
    if (!QImageReader::supportedImageFormats().contains("webp"))
        qWarning("This Qt can't read WebP, so the pictures of the players will be missing: install its Image Formats module (qt6-imageformats).");
    loadBundledFonts();
    {
        QFont ui(QStringLiteral("Adwaita Sans"));
        ui.setPointSizeF(QApplication::font().pointSizeF());
        QApplication::setFont(ui);
    }
    applyPalette();
    Localization lang(nullptr);

    QCommandLineParser cli;
    cli.setApplicationDescription(QStringLiteral("Neco's Miniplayer — a floating, fully customizable music mini player"));
    cli.addHelpOption();
    cli.addVersionOption();
    QCommandLineOption editorOpt(QStringLiteral("editor"), QStringLiteral("Open the editor for the active player."));
    QCommandLineOption galleryOpt(QStringLiteral("gallery"), QStringLiteral("Open the \"My players\" gallery."));
    QCommandLineOption useOpt(QStringLiteral("use"), QStringLiteral("Switch the active player (id or name, e.g. turntable, \"Record sleeve\")."), QStringLiteral("player"));
    QCommandLineOption screenOpt(QStringLiteral("screen"), QStringLiteral("Move the player to a monitor (e.g. DP-1)."), QStringLiteral("name"));
    QCommandLineOption toggleOpt(QStringLiteral("toggle"), QStringLiteral("Show or hide the player."));
    QCommandLineOption trayOpt(QStringLiteral("tray"), QStringLiteral("Start without opening a window, the way it starts with the computer."));
    QCommandLineOption diagnoseOpt(QStringLiteral("diagnose"), QStringLiteral("Print diagnostics and exit."));
    QCommandLineOption demoDataOpt(QStringLiteral("demo-data"), QStringLiteral("Show sample data instead of the music that is playing (for screenshots)."));
    QCommandLineOption renderOpt(QStringLiteral("render"), QStringLiteral("Render player <file> to a PNG and exit (several: repeat it)."), QStringLiteral("file"));
    QCommandLineOption outOpt(QStringLiteral("out"), QStringLiteral("Output PNG for --render, or a folder: one PNG per player, named after it."), QStringLiteral("png"), QStringLiteral("player.png"));
    QCommandLineOption bgOpt(QStringLiteral("background"), QStringLiteral("Background color for --render."), QStringLiteral("color"), QStringLiteral("transparent"));
    QCommandLineOption scaleOpt(QStringLiteral("scale"), QStringLiteral("Scale for --render."), QStringLiteral("factor"), QStringLiteral("2"));
    QCommandLineOption sizeOpt(QStringLiteral("size"), QStringLiteral("For --render: show the player resized to WIDTHxHEIGHT."), QStringLiteral("WxH"));
    QCommandLineOption framesOpt(QStringLiteral("frames"), QStringLiteral("How many frames --render saves (animation)."), QStringLiteral("n"), QStringLiteral("1"));
    QCommandLineOption fpsOpt(QStringLiteral("fps"), QStringLiteral("Frames per second for an animated --render."), QStringLiteral("fps"), QStringLiteral("20"));
    QCommandLineOption songOpt(QStringLiteral("song"), QStringLiteral("For --render: what the sample song is called."), QStringLiteral("Title|Artist|Album"));
    QCommandLineOption artOpt(QStringLiteral("art"), QStringLiteral("For --render: the picture on the sample song's cover."), QStringLiteral("file"));
    QCommandLineOption noArtOpt(QStringLiteral("no-art"), QStringLiteral("For --render: a song without a cover."));
    QCommandLineOption pausedOpt(QStringLiteral("paused"), QStringLiteral("For --render: the song is paused."));
    QCommandLineOption hoverOpt(QStringLiteral("hover"), QStringLiteral("For --render: the mouse is over the player."));
    QCommandLineOption atOpt(QStringLiteral("at"), QStringLiteral("For --render: how far along the song is (0 to 1)."), QStringLiteral("part"));
    QCommandLineOption volumeOpt(QStringLiteral("volume"), QStringLiteral("For --render: the volume shown (0 to 1)."), QStringLiteral("level"));
    QCommandLineOption snapshotOpt(QStringLiteral("snapshot"), QStringLiteral("Save pictures of the app windows into <folder> and exit."), QStringLiteral("folder"));
    cli.addOptions({editorOpt, galleryOpt, useOpt, screenOpt, toggleOpt, trayOpt, diagnoseOpt, demoDataOpt, renderOpt, outOpt, bgOpt,
                    scaleOpt, sizeOpt, framesOpt, fpsOpt, songOpt, artOpt, noArtOpt, pausedOpt, hoverOpt, atOpt, volumeOpt, snapshotOpt});
    cli.addPositionalArgument(QStringLiteral("players"), QStringLiteral(".neco players or .necopack template packs to import."),
                              QStringLiteral("[file.neco|file.necopack...]"));
    cli.process(app);

    QLockFile instanceLock(SingleInstance::lockPath());
    MediaController media(nullptr);
    AudioAnalyzer audio(nullptr);
    SkinManager skins(nullptr);
    OverlayController overlay(nullptr);
    AppInfo info(nullptr);
    Lyrics lyrics(nullptr);
    StreamShare streaming(nullptr);
    AutoSwitch autoSwitch(nullptr);
    UpdateChecker updates(nullptr);
    BrowserBridge bridge(nullptr);
    media.setBridge(&bridge);
    // Pictures (--render, --snapshot) may be taken next to the real player: they show these
    // settings but never act on them (no lookups, no now-playing files, no switching players).
    if (cli.isSet(renderOpt) || cli.isSet(snapshotOpt) || cli.isSet(diagnoseOpt)) {
        lyrics.setPassive();
        autoSwitch.setPassive();
    }

    if (cli.isSet(diagnoseOpt)) {
        overlay.initGlobalShortcut();
        return diagnose(media, skins, overlay);
    }
    media.setDemoMode(cli.isSet(demoDataOpt));

    QQmlApplicationEngine engine;
    lang.setEngine(&engine);

    // ---- Thumbnail mode: render players with sample data and save them ----
    if (cli.isSet(renderOpt)) {
        const QStringList files = cli.values(renderOpt);
        const QString out = cli.value(outOpt);
        const bool toFolder = files.size() > 1 || out.endsWith(QLatin1Char('/')) || QFileInfo(out).isDir();
        if (toFolder)
            QDir().mkpath(out);
        // The picture stays a sane size whatever the command line says.
        bool scaleOk = false;
        const double scale = qBound(0.25, cli.value(scaleOpt).toDouble(&scaleOk), 8.0);
        const QString size = cli.value(sizeOpt);
        const double viewW = qBound(0.0, size.section(QLatin1Char('x'), 0, 0).toDouble(), 4000.0);
        const double viewH = qBound(0.0, size.section(QLatin1Char('x'), 1, 1).toDouble(), 4000.0);
        int frames = qMax(1, cli.value(framesOpt).toInt());

        QVariantMap song;
        if (cli.isSet(songOpt)) {
            const QStringList parts = cli.value(songOpt).split(QLatin1Char('|'));
            song = {{QStringLiteral("title"), parts.value(0)}, {QStringLiteral("artist"), parts.value(1)}, {QStringLiteral("album"), parts.value(2)}};
        }
        if (cli.isSet(noArtOpt))
            song.insert(QStringLiteral("art"), QString());
        else if (cli.isSet(artOpt))
            song.insert(QStringLiteral("art"), QUrl::fromLocalFile(QFileInfo(cli.value(artOpt)).absoluteFilePath()).toString());
        auto part = [&cli](const QCommandLineOption &o) { return cli.isSet(o) ? qBound(0.0, cli.value(o).toDouble(), 1.0) : -1.0; };
        const bool paused = cli.isSet(pausedOpt);
        if (!paused) {
            audio.setSimulate(true);
            audio.setActive(true);
        }

        struct Shot {
            QQuickWindow *window;
            QString out;
        };
        QList<Shot> shots;
        QSet<QString> outputs;
        for (const QString &file : files) {
            const QString output = toFolder ? QDir(out).filePath(QFileInfo(file).completeBaseName() + QStringLiteral(".png")) : out;
#ifdef Q_OS_WIN
            const QString key = output.toCaseFolded();
#else
            const QString key = output;
#endif
            if (outputs.contains(key)) {
                qCritical("%s", qPrintable(QCoreApplication::translate("main", "Two players would write to %1.").arg(output)));
                return 1;
            }
            outputs.insert(key);
            QFile f(file);
            if (!f.open(QIODevice::ReadOnly)) {
                qCritical("Could not open %s", qPrintable(file));
                return 1;
            }
            // Checked and cleaned exactly like a player you import.
            QString error;
            const QString skinText = SkinManager::validateJson(f.read(40 * 1024 * 1024 + 1), &error);
            if (skinText.isEmpty()) {
                qCritical("%s: %s", qPrintable(file), qPrintable(error));
                return 1;
            }
            const bool hasHtml = skinText.contains(QLatin1String("\"type\": \"html\"")) || skinText.contains(QLatin1String("\"type\":\"html\""));
            if (hasHtml && frames > 1) {
                // Grabbing a window with Chromium inside many times in a row crashes Chromium.
                std::fprintf(stderr, "Players with HTML/CSS can only be saved as a still image: saving 1 frame.\n");
                frames = 1;
            }
            engine.setInitialProperties({
                {QStringLiteral("skinJson"), skinText},
                {QStringLiteral("background"), QColor::fromString(cli.value(bgOpt))},
                {QStringLiteral("renderScale"), scaleOk ? scale : 2.0},
                {QStringLiteral("viewWidth"), viewW},
                {QStringLiteral("viewHeight"), viewH},
                {QStringLiteral("song"), song},
                {QStringLiteral("at"), part(atOpt)},
                {QStringLiteral("volume"), part(volumeOpt)},
                {QStringLiteral("paused"), paused},
                {QStringLiteral("hover"), cli.isSet(hoverOpt)},
            });
            const auto before = engine.rootObjects().size();
            engine.loadFromModule("Necos", "RenderHost");
            if (engine.rootObjects().size() == before)
                return 1;
            auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().last());
            // (drawn in software, the cover is a canvas, which only paints in a window that is on screen)
            if (frames > 1 || hasHtml || window->rendererInterface()->graphicsApi() == QSGRendererInterface::Software)
                overlay.showBehindEverything(window);
            shots << Shot{window, output};
        }
        // Without a GPU (e.g. the offscreen platform) Qt draws in software, which has no shaders.
        if (shots.first().window->rendererInterface()->graphicsApi() == QSGRendererInterface::Software)
            qWarning("Software rendering: picture fills and effects are left out of this image (QT_QUICK_BACKEND=rhi draws them)");
        const int interval = 1000 / qBound(1, cli.value(fpsOpt).toInt(), 60);
        auto *grabber = new QTimer(&app);
        int done = 0;
        QObject::connect(grabber, &QTimer::timeout, &app, [&, shots, frames, grabber] {
            for (const Shot &shot : shots) {
                QString name = shot.out;
                if (frames > 1) {
                    const QFileInfo fi(shot.out);
                    name = fi.dir().filePath(fi.completeBaseName() + QLatin1Char('-') + QString::number(done).rightJustified(3, QLatin1Char('0'))
                                             + QLatin1Char('.') + fi.suffix());
                }
                if (!shot.window->grabWindow().save(name)) {
                    qCritical("Could not save %s", qPrintable(name));
                    grabber->stop();
                    QCoreApplication::exit(1);
                    return;
                }
            }
            if (++done >= frames) {
                grabber->stop();
                for (const Shot &shot : shots)
                    std::printf("Saved: %s%s\n", qPrintable(shot.out), frames > 1 ? " (sequence)" : "");
                QCoreApplication::exit(0);
            }
        });
        QTimer::singleShot(1400, grabber, [grabber, interval] { grabber->start(interval); });
        return app.exec();
    }

    // ---- Single instance: if already running, hand the request over and quit ----
    QStringList messages;
    for (const auto &file : cli.positionalArguments())
        messages << QStringLiteral("import:") + QFileInfo(file).absoluteFilePath();
    if (cli.isSet(useOpt))
        messages << QStringLiteral("use:") + cli.value(useOpt);
    if (cli.isSet(screenOpt))
        messages << QStringLiteral("screen:") + cli.value(screenOpt);
    if (cli.isSet(toggleOpt))
        messages << QStringLiteral("toggle");
    if (cli.isSet(editorOpt))
        messages << QStringLiteral("editor");
    // Opened by hand, it always shows something: with no music playing, the player alone wouldn't.
    if (cli.isSet(galleryOpt) || (messages.isEmpty() && !cli.isSet(snapshotOpt) && !cli.isSet(trayOpt)))
        messages << QStringLiteral("gallery");

    const QString socketName = SingleInstance::socketName();
    // Only the launch holding this lock becomes the player. Two launches at the same moment (a
    // double click, autostart plus a click) both find nobody listening yet: the one that loses
    // the race waits for the winner to listen and hands its requests over.
    instanceLock.setStaleLockTime(0); // stale only when its process is gone (a crash)
    if (!cli.isSet(snapshotOpt)) {
        if (sendToRunningPlayer(socketName, messages))
            return 0;
        // (a lock that can't be created at all, e.g. no runtime folder, doesn't stop the player)
        if (!instanceLock.tryLock(200) && instanceLock.error() == QLockFile::LockFailedError) {
            for (int i = 0; i < 10; ++i) {
                if (sendToRunningPlayer(socketName, messages))
                    return 0;
                QThread::msleep(300);
            }
            qCritical("Neco's Miniplayer is already running but doesn't answer (lock: %s)", qPrintable(SingleInstance::lockPath()));
            return 1;
        }
    }
    QLocalServer instanceServer;
    instanceServer.setSocketOptions(QLocalServer::UserAccessOption);
    // `--snapshot` may run next to your real player: it never touches its socket (removing it
    // would make the next launch start a second player instead of talking to the first one).
    if (!cli.isSet(snapshotOpt) && !socketName.isEmpty()) {
        // We hold the lock, but a player that still answers on the socket keeps it (one started
        // with another runtime folder finds the same one): it gets the requests.
        if (sendToRunningPlayer(socketName, messages))
            return 0;
        QLocalServer::removeServer(socketName); // nobody answers: a socket left there is from a crash
        if (!instanceServer.listen(socketName))
            qWarning("Could not open the single-instance socket (%s): a second launch will start another player",
                     qPrintable(instanceServer.errorString()));
    }

    // ---- Normal mode: floating player + tray (+ main window on demand) ----
    engine.loadFromModule("Necos", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;
    QObject *root = engine.rootObjects().first();
    if (auto *window = root->property("overlay").value<QWindow *>())
        overlay.attach(window);
    if (!cli.isSet(snapshotOpt)) {
        QObject::connect(&media, &MediaController::likeSaveFailed, &app, [](const QString &message) {
            auto *box = new QMessageBox(QMessageBox::Warning, QApplication::applicationDisplayName(), message);
            box->setAttribute(Qt::WA_DeleteOnClose);
            box->show();
        });
        streaming.activate();
        overlay.initTray();
        OverlayController::repairAutostart();
        updates.start();
        // The music sites take the look of the player you use (and its album colors).
        bridge.followTheme(skins, media);
        bridge.activate();
    }
    overlay.initGlobalShortcut();
    root->setProperty("ready", true);

    auto handle = [root, &skins, &overlay](const QString &msg) {
        if (msg.startsWith(QStringLiteral("token:"))) {
            // For the window the next lines open or bring forward; worth nothing a moment later.
            const QByteArray token = msg.mid(6).toUtf8();
            qputenv("XDG_ACTIVATION_TOKEN", token);
            QTimer::singleShot(3000, root, [token] {
                if (qgetenv("XDG_ACTIVATION_TOKEN") == token)
                    qunsetenv("XDG_ACTIVATION_TOKEN");
            });
        } else if (msg.startsWith(QStringLiteral("use:"))) {
            // Accepts the id ("turntable", "builtin:turntable", "my-player") or the name ("Turntable").
            const QString want = msg.mid(4).trimmed();
            for (const auto &v : skins.listSkins()) {
                const auto m = v.toMap();
                const QString id = m.value(QStringLiteral("id")).toString();
                if (id == want || id == QStringLiteral("builtin:") + want
                    || m.value(QStringLiteral("name")).toString().compare(want, Qt::CaseInsensitive) == 0
                    || m.value(QStringLiteral("displayName")).toString().compare(want, Qt::CaseInsensitive) == 0) {
                    skins.setActiveSkinId(id);
                    overlay.setShown(true);
                    break;
                }
            }
        } else if (msg.startsWith(QStringLiteral("screen:"))) {
            overlay.setScreenName(msg.mid(7).trimmed());
        } else if (msg == QLatin1String("toggle")) {
            overlay.toggleShown();
        } else if (msg.startsWith(QStringLiteral("import:"))) {
            QMetaObject::invokeMethod(root, "importFile", Q_ARG(QVariant, QUrl::fromLocalFile(msg.mid(7))));
        } else if (msg == QLatin1String("editor")) {
            QMetaObject::invokeMethod(root, "openEditor");
        } else if (msg == QLatin1String("gallery")) {
            QMetaObject::invokeMethod(root, "openGallery");
        }
    };
    QObject::connect(&instanceServer, &QLocalServer::newConnection, root, [&instanceServer, handle] {
        while (auto *c = instanceServer.nextPendingConnection()) {
            QObject::connect(c, &QLocalSocket::readyRead, c, [c, handle] {
                while (c->canReadLine())
                    handle(QString::fromUtf8(c->readLine()).trimmed());
            });
            QObject::connect(c, &QLocalSocket::disconnected, c, &QObject::deleteLater);
        }
    });

#ifndef Q_OS_WIN
    // If something wipes the socket file (a /tmp cleaner…), put it back, or the next launch would
    // start a second player instead of talking to this one.
    if (!cli.isSet(snapshotOpt) && !socketName.isEmpty()) {
        auto *socketGuard = new QTimer(&app);
        QObject::connect(socketGuard, &QTimer::timeout, &app, [&instanceServer, socketName] {
            if (!QFile::exists(instanceServer.fullServerName())) {
                instanceServer.close();
                instanceServer.listen(socketName);
            }
        });
        socketGuard->start(30 * 1000);
    }
#endif

    // First launch: show the gallery so people pick a look.
    QSettings settings;
    const bool firstRun = !settings.value(QStringLiteral("app/welcomed")).toBool();
    if (!cli.isSet(snapshotOpt)) {
        settings.setValue(QStringLiteral("app/welcomed"), true);
        if (firstRun) { // the gallery explains the basics until you close the strip
            info.showWelcomeStrip();
            if (messages.isEmpty())
                messages << QStringLiteral("gallery");
        }
    }
    for (const auto &m : std::as_const(messages)) {
        if (m != QLatin1String("toggle")) // (it wasn't running: starting shows the player)
            handle(m);
    }

    // ---- --snapshot: the app photographs its own windows, behind everything (never steals focus) ----
    if (cli.isSet(snapshotOpt)) {
        const QString dir = cli.value(snapshotOpt);
        QDir().mkpath(dir);
        root->setProperty("snapshotMode", true);
        auto appWindow = [root]() -> QQuickWindow * {
            return qobject_cast<QQuickWindow *>(root->property("mainWindow").value<QObject *>());
        };
        // One window, shown behind every other window; each picture sets it up (page, dialog…),
        // waits for it to draw and grabs it.
        struct Shot {
            const char *step, *file;
        };
        static const Shot shots[] = {
            {"gallery", nullptr}, // warm-up: the first frames take a while to draw everything
            {"gallery", "gallery.png"},
            {"editor", "editor.png"},
            {"add", "add-element.png"},
            {"shortcuts", "shortcuts.png"},
            {"settings", "settings.png"},
            {"sources", "sources.png"},
            {"player-settings", "settings-player.png"},
            {"autoswitch", "settings-autoswitch.png"},
            {"about", "about.png"},
            {"liked", "liked.png"},
            {"welcome", "welcome.png"},
        };
        auto *overlayWindow = qobject_cast<QQuickWindow *>(root->property("overlay").value<QWindow *>());
        auto next = std::make_shared<int>(0);
        // The steps go on through timers: each pending timer keeps the function it will call
        // alive, and a function never holds itself (that cycle would never be freed).
        auto step = std::make_shared<std::function<void()>>();
        const std::weak_ptr<std::function<void()>> weakStep = step;
        *step = [=, &app, &overlay]() {
            if (*next >= int(std::size(shots))) {
                QMetaObject::invokeMethod(root, "closeWindow");
                if (overlayWindow && overlayWindow->isVisible())
                    overlayWindow->grabWindow().save(dir + QStringLiteral("/player.png"));
                overlay.menuPicture().save(dir + QStringLiteral("/menu.png"));
                std::printf("Pictures saved in %s\n", qPrintable(dir));
                QCoreApplication::quit();
                return;
            }
            const Shot shot = shots[(*next)++];
            if (auto *w = appWindow())
                QMetaObject::invokeMethod(w, "prepareSnapshot", Q_ARG(QVariant, QString::fromLatin1(shot.step)));
            const auto self = weakStep.lock(); // (the timer calling this holds it)
            auto grab = std::make_shared<std::function<void(int)>>();
            const std::weak_ptr<std::function<void(int)>> weakGrab = grab;
            *grab = [=, &app](int attempt) {
                QQuickWindow *w = appWindow();
                const QImage img = w ? w->grabWindow() : QImage();
                if (notDrawnYet(img) && attempt < 12) {
                    QTimer::singleShot(500, &app, [again = weakGrab.lock(), attempt] { (*again)(attempt + 1); });
                    return;
                }
                if (shot.file && (notDrawnYet(img) || !img.save(dir + QLatin1Char('/') + QLatin1String(shot.file)))) {
                    qCritical("Could not take the picture of the %s", shot.step);
                    QCoreApplication::exit(1);
                    return;
                }
                QTimer::singleShot(200, &app, [self] { (*self)(); });
            };
            QTimer::singleShot(1500, &app, [grab] { (*grab)(0); });
        };
        QTimer::singleShot(600, &app, [=, &app, &overlay] {
            QMetaObject::invokeMethod(root, "openWindow", Q_ARG(QVariant, QStringLiteral("gallery")));
            overlay.showBehindEverything(appWindow());
            QTimer::singleShot(1000, &app, [step] { (*step)(); });
        });
    }
#ifdef Q_OS_LINUX
    quitOnSignals(&app);
#endif
    return app.exec();
}
