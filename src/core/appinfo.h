#pragma once

#include <QObject>
#include <QSize>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QQmlEngine;

// About the app: its version, the links it was built with (website, issues, support), the license
// texts, and the few one-time hints the app shows (welcome strip, support nudge).
class AppInfo : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(AppInfo)
    QML_SINGLETON
    Q_PROPERTY(QString version READ version CONSTANT)
    // Empty unless set at build time (NECO_*_URL): the matching buttons hide themselves.
    Q_PROPERTY(QString supportUrl READ supportUrl CONSTANT)
    Q_PROPERTY(QString websiteUrl READ websiteUrl CONSTANT)
    Q_PROPERTY(QString issuesUrl READ issuesUrl CONSTANT)
    // First run: the gallery greets you with a small "how it works" strip until you close it.
    Q_PROPERTY(bool welcomeStrip READ welcomeStrip NOTIFY welcomeStripChanged)
    // After your third own player: a one-time, gentle "you can support the app" note.
    Q_PROPERTY(bool supportNudge READ supportNudge NOTIFY supportNudgeChanged)
    // Settings → General → "Reduce motion": the app's windows and the floating player keep still
    // (no slides, zooms, song-change or click effects, no moving decorations; fades stay). Starts
    // as the desktop says.
    Q_PROPERTY(bool reduceMotion READ reduceMotion WRITE setReduceMotion NOTIFY reduceMotionChanged)

public:
    explicit AppInfo(QObject *parent);
    ~AppInfo() override;
    static AppInfo *instance() { return s_instance; }
    static AppInfo *create(QQmlEngine *, QJSEngine *);

    QString version() const;
    static QString supportUrl();
    static QString websiteUrl();
    static QString issuesUrl();
    // "necos-miniplayer/1.2.0 (+https://…)": how the app introduces itself to web services.
    static QByteArray userAgent();
    // The AppImage this runs from ("" = not one). Its files are a temporary mount, gone when it
    // closes: whatever has to last names the AppImage itself.
    static QString appImage();
    static QString programPath(); // what starts the app again

    bool welcomeStrip() const { return m_welcomeStrip; }
    Q_INVOKABLE void showWelcomeStrip(); // first run (and `--snapshot`)
    Q_INVOKABLE void dismissWelcomeStrip();

    bool supportNudge() const { return m_supportNudge; }
    // A player of yours was saved for the first time: the third one (if a support link was set
    // at build time) brings up the note, once ever.
    Q_INVOKABLE void notePlayerCreated();
    Q_INVOKABLE void dismissSupportNudge();

    bool reduceMotion() const { return m_reduceMotion; }
    void setReduceMotion(bool on);
    // The desktop's own "no animations" setting (KDE, GNOME/GTK, Windows), if any.
    static bool systemReducesMotion();

    Q_INVOKABLE QString licenseText() const;    // LICENSE
    Q_INVOKABLE QString thirdPartyText() const; // THIRD-PARTY.md
    Q_INVOKABLE void openSupport() const;

    // How large a window can open and still be whole on the screen, with its title bar.
    Q_INVOKABLE QSize roomForWindow() const;

    // Letters smoothed in gray, whatever the system does elsewhere: with a color for every third of
    // a pixel, what floats over your desktop gets colored edges and the dots of a pixel font blur.
    Q_INVOKABLE void smoothInGray(QObject *text) const;

    // The window closed, and everything in it is gone: what it took goes back to the system.
    Q_INVOKABLE void releaseMemory();

signals:
    void welcomeStripChanged();
    void supportNudgeChanged();
    void reduceMotionChanged();

private:
    static AppInfo *s_instance;
    bool m_welcomeStrip = false;
    bool m_supportNudge = false;
    bool m_reduceMotion = false;
};
