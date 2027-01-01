#pragma once

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QRectF>
#include <QSizeF>
#include <QTemporaryDir>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
#include <memory>

class QFile;
class QJSEngine;
class QQmlEngine;

// Players ("skins") are .neco files: plain JSON (never executable code) with images and fonts
// embedded as base64 — a single file you can send to anyone.
class SkinManager : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Skins)
    QML_SINGLETON
    Q_PROPERTY(QString activeSkinId READ activeSkinId WRITE setActiveSkinId NOTIFY activeSkinIdChanged)
    // What the player falls back to when the active one can't be loaded any more.
    Q_PROPERTY(QString defaultSkinId READ defaultSkinId CONSTANT)
    Q_PROPERTY(QString skinsFolder READ skinsFolder CONSTANT)
    // The player file format this app writes (older files are brought up to it when loaded).
    Q_PROPERTY(int formatVersion READ formatVersion CONSTANT)
    Q_PROPERTY(int revision READ revision NOTIFY skinsChanged)
    // Starred players: the only ones listed in the tray / player menu.
    Q_PROPERTY(QStringList favorites READ favorites NOTIFY favoritesChanged)
    // The HTML/CSS element uses Chromium; NECO_NO_WEB=1 turns it off (tests, machines without a GPU).
    Q_PROPERTY(bool webEnabled READ webEnabled CONSTANT)

public:
    static inline const QString kFormat = QStringLiteral("necos-miniplayer-skin");
    static inline const QString kExtension = QStringLiteral(".neco");
    static inline const QString kPackExtension = QStringLiteral(".necopack"); // a ZIP of players
    static inline const QString kDefaultSkin = QStringLiteral("builtin:card");

    // No default argument on purpose: a default-constructible singleton would make QML create a
    // second instance instead of calling create() and using the app's one.
    explicit SkinManager(QObject *parent);
    ~SkinManager() override;
    static SkinManager *instance() { return s_instance; }
    static SkinManager *create(QQmlEngine *, QJSEngine *);

    QString activeSkinId() const { return m_active; }
    void setActiveSkinId(const QString &id);
    QString defaultSkinId() const { return kDefaultSkin; }
    QString skinsFolder() const { return m_dir; }
    int revision() const { return m_revision; }
    static int formatVersion();
    bool webEnabled() const { return !qEnvironmentVariableIsSet("NECO_NO_WEB"); }

    Q_INVOKABLE QVariantList listSkins() const;
    Q_INVOKABLE QString loadSkin(const QString &id, const QString &stamp = {}) const;   // JSON text ("" if missing)
    Q_INVOKABLE QString saveSkin(const QString &json);      // returns the saved id ("" = error)
    Q_INVOKABLE QString saveError() const { return m_saveError; }
    Q_INVOKABLE QString duplicateSkin(const QString &id);
    Q_INVOKABLE bool deleteSkin(const QString &id); // for good
    // Deleting from the gallery: only to the system's trash. {ok, trashed}
    Q_INVOKABLE QVariantMap removeSkin(const QString &id);
    Q_INVOKABLE bool isBuiltin(const QString &id) const;
    // A built-in player that is gone → the one that took its place (any other id stays as it is).
    static QString current(const QString &id);
    Q_INVOKABLE bool exists(const QString &id) const; // there and loadable (a broken file doesn't count)
    Q_INVOKABLE bool hasFile(const QString &id) const; // its file is there, loadable or not
    QStringList favorites() const { return m_favorites; }
    Q_INVOKABLE bool isFavorite(const QString &id) const { return m_favorites.contains(id); }
    Q_INVOKABLE void setFavorite(const QString &id, bool on);

    Q_INVOKABLE QString exportSkin(const QString &json, const QUrl &file) const; // "" = ok, else an error
    // A .neco, or a .necopack (several players): {ok, id, name, error} (+ {count, pack} for packs).
    Q_INVOKABLE QVariantMap importSkin(const QUrl &file);
    Q_INVOKABLE QString suggestedFileName(const QString &json) const;

    Q_INVOKABLE QVariantMap fileToAsset(const QUrl &file) const;    // {ok, kind, name, data, width, height, error}
    Q_INVOKABLE QVariantMap importSvgShape(const QUrl &file) const; // {ok, path, viewBox, warning, error}
    Q_INVOKABLE QUrl assetUrl(const QString &dataUri);              // data: → cached file
    Q_INVOKABLE void openSkinsFolder() const;

    // The gallery shows a still picture of every player: taken once, then read from the cache
    // folder. {url, left, top, right, foot}: the file, and how much of the picture is empty (or
    // faint shadow) at its edges, so that players line up by what one sees. {} = not taken yet.
    // `look` is whatever else changes it (the language, the renderer).
    Q_INVOKABLE QVariantMap still(const QString &id, const QString &look, const QSizeF &size, qreal ratio) const;
    // Some versions of Qt count the size of a grab in pixels of the screen, others don't: ask for
    // grabSize(); {again: true} = it came out at another size, ask once more.
    Q_INVOKABLE QSize grabSize(const QSizeF &size, qreal ratio) const;
    Q_INVOKABLE QVariantMap keepStill(const QString &id, const QString &look, const QSizeF &size, qreal ratio, QObject *grab, const QString &stamp = {});

    // Sanitizes a player that came from outside. "" = ok, else an error message.
    static QString validate(QJsonObject &skin);
    // The same for a player's raw file contents (e.g. a file given on the command line): the
    // sanitized JSON, or "" with the reason in `error`.
    static QString validateJson(const QByteArray &json, QString *error = nullptr);
    // A few built-in players the player's menu offers until you star your own.
    static QStringList suggestedPlayers();
    // The ranges validate() clamps element numbers to: {type or "fx"/"react"/"anim": {key: [lo, hi]}}.
    Q_INVOKABLE QVariantMap numberLimits() const;
    static QVariantMap svgToPath(const QByteArray &svg);

signals:
    void favoritesChanged();
    void activeSkinIdChanged();
    void activeFileChanged();
    void skinSaved(const QString &id);
    void skinsChanged();

private:
    QString pathFor(const QString &id) const;
    QString uniqueId(const QString &name) const;
    void saveFavorites() const;
    void notifyChanged();
    void normalizeFolder();
    void cleanAssetCache() const;
    QString stillPath(const QString &id, const QString &look, const QSizeF &size, qreal ratio, const QString &stamp) const;
    QVariantMap importPack(QFile &file);
    QString writeSkin(QJsonObject skin, bool *isNew);
    void forget(const QString &id); // a deleted player: not active, not a favorite

    static SkinManager *s_instance;

    QString m_dir;
    QString m_cacheDir;
    std::unique_ptr<QTemporaryDir> m_spareDir; // where pictures go when that one can't be written
    QString m_saveError;
    QString m_active;
    QStringList m_favorites;
    int m_revision = 0;
    QHash<QString, QUrl> m_assetCache;
    // listSkins() reads a file again only when it changed (the gallery asks on every change).
    struct Listed {
        QDateTime modified;
        QString stamp;
        qint64 size = -1, changed = 0;
        QJsonObject meta; // {} = not a valid player
        double width = 0, height = 0;
        QRectF reach; // the part of it its layers can get to
    };
    mutable QHash<QString, Listed> m_listed;
    QHash<qreal, qreal> m_grabExcess; // how many times bigger than asked they come, by the screen's ratio
    QFileSystemWatcher m_watcher;
    QTimer m_watchDebounce;
};
