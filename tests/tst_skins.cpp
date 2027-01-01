#include "localization.h"
#include "skinmanager.h"
#include "wholefile.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>
#include <QSettings>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QtTest>
#include <thread>

class TstSkins : public QObject
{
    Q_OBJECT

    static QJsonObject minimalSkin(const QString &name = QStringLiteral("My Player"))
    {
        QJsonObject frame{{"type", "frame"}, {"x", 10}, {"y", 10}, {"w", 100}, {"h", 50}, {"props", QJsonObject{{"shape", "cloud"}}}};
        return QJsonObject{
            {"format", "necos-miniplayer-skin"}, {"version", 1},
            {"meta", QJsonObject{{"name", name}, {"author", "tester"}}},
            {"canvas", QJsonObject{{"width", 300}, {"height", 120}}},
            {"assets", QJsonObject()},
            {"elements", QJsonArray{frame}},
        };
    }
    static QString json(const QJsonObject &o) { return QString::fromUtf8(QJsonDocument(o).toJson(QJsonDocument::Compact)); }

private slots:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("necos-test"));
        QCoreApplication::setApplicationName(QStringLiteral("necos-test"));
        QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/necos-miniplayer").removeRecursively();
        QDir(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/necos-miniplayer").removeRecursively();
    }

    void builtinsLoad()
    {
        SkinManager m(nullptr);
        const auto list = m.listSkins();
        QStringList ids;
        for (const auto &v : list)
            ids << v.toMap().value("id").toString();
        // Few, on purpose, and the one everybody starts with opens the list.
        QCOMPARE(ids.first(), SkinManager::kDefaultSkin);
        QVERIFY2(ids.size() >= 20 && ids.size() <= 30, qPrintable(QString::number(ids.size())));
        const QStringList families{"everyday", "hifi", "paper", "screens", "lyrics", "stream"};
        int upright = 0;
        for (const auto &v : list) {
            const auto map = v.toMap();
            const QString id = map.value("id").toString();
            const auto txt = m.loadSkin(id);
            QVERIFY2(!txt.isEmpty(), qPrintable(id));
            const auto obj = QJsonDocument::fromJson(txt.toUtf8()).object();
            QCOMPARE(obj.value("id").toString(), id);
            QVERIFY(obj.value("elements").toArray().size() > 0);
            // Built-in templates: English name, a description, tags, and they fit a gallery card at 1:1.
            QVERIFY2(!map.value("displayName").toString().isEmpty(), qPrintable(id));
            QVERIFY2(!map.value("description").toString().isEmpty(), qPrintable(id));
            const QStringList tags = map.value("tags").toStringList(); // the shelf of the gallery it stands on
            QVERIFY2(tags.size() == 1 && families.contains(tags.first()), qPrintable(id));
            const auto canvas = obj.value("canvas").toObject();
            // (a slim bar for the edge of the screen may stand taller: the gallery still shows it at 1:1)
            const int cw = canvas.value("width").toInt(), ch = canvas.value("height").toInt();
            QVERIFY2((cw <= 390 && ch <= 264) || (cw <= 264 && ch <= 360) || (cw <= 96 && ch <= 360), qPrintable(id));
            // The gallery sorts players by their real shape ("Square & tall").
            QCOMPARE(map.value("width").toDouble(), canvas.value("width").toDouble());
            QCOMPARE(map.value("height").toDouble(), canvas.value("height").toDouble());
            if (canvas.value("width").toDouble() <= canvas.value("height").toDouble() * 1.15)
                ++upright;
            QCOMPARE(obj.value("version").toInt(), SkinManager::formatVersion());
            // No built-in template may need Chromium: the gallery has to stay light.
            for (const auto &e : obj.value("elements").toArray())
                QVERIFY2(e.toObject().value("type").toString() != "html", qPrintable(id));
        }
        QVERIFY2(upright >= 3, "square and upright players");
    }

    // The 60 built-in players of 1.4: whoever used, starred or scheduled one finds the closest new one.
    void goneBuiltinsHandOver()
    {
        const QStringList before{
            "aero-bubble", "album-card", "aurora", "bare-text", "bass-orb", "blueprint", "bubblegum",
            "bus-sign", "calculator", "cassette", "chrome-y2k", "classic-98", "clean-card", "cyber-glitch",
            "daylight", "departures", "edge-ticker", "fluffy-cloud", "folio", "frosted-glass", "glossy-blue",
            "glossy-green", "herbarium", "jelly", "karaoke-tv", "kitty-window", "lava-lamp", "living-cover",
            "lofi-cafe", "luna", "lyric-notebook", "lyrics-card", "matcha", "matinee", "midnight", "neco-says",
            "neon-alley", "neon-hud", "night-drive", "night-shift", "ocean", "pixel-retro", "pocket-mp3",
            "polaroid", "prism", "pulse", "retro-radio", "rgb-gamer", "sakura", "school-binder", "sky-gadget",
            "square-widget", "strawberry-milk", "subtitle-strip", "swiss", "synthwave", "terminal", "tiny-pill",
            "vinyl-deck", "webcore"};
        QCOMPARE(before.size(), 60);
        {
            SkinManager m(nullptr);
            for (const auto &name : before) {
                const QString now = SkinManager::current("builtin:" + name);
                QVERIFY2(m.exists(now), qPrintable(name + " -> " + now));
                QVERIFY(!m.loadSkin(now).isEmpty());
            }
            QCOMPARE(SkinManager::current("builtin:card"), QStringLiteral("builtin:card"));
            QCOMPARE(SkinManager::current("my-own-player"), QStringLiteral("my-own-player"));
            QCOMPARE(SkinManager::current(""), QString());
        }
        QSettings s;
        const QVariant active = s.value("skin/active"), favorites = s.value("skin/favorites");
        s.setValue("skin/active", "builtin:vinyl-deck");
        s.setValue("skin/favorites", QStringList{"builtin:fluffy-cloud", "builtin:kitty-window", "builtin:neon-hud", "mine"});
        {
            SkinManager m(nullptr);
            QCOMPARE(m.activeSkinId(), QStringLiteral("builtin:turntable"));
            const auto old = s.value("skin/favorites").toStringList();
            m.setFavorite("builtin:cassette", true);
            m.setFavorite("builtin:cassette", false);
            QCOMPARE(s.value("skin/favorites").toStringList(), old);
            QCOMPARE(m.favorites(), (QStringList{"builtin:window-cat", "builtin:vu", "mine"})); // (one star for two that became one)
        }
        active.isValid() ? s.setValue("skin/active", active) : s.remove("skin/active");
        favorites.isValid() ? s.setValue("skin/favorites", favorites) : s.remove("skin/favorites");
    }

    // Your own SVG shapes in players made before format 3 keep their look: cut with even-odd, and
    // (without a viewBox) measured the old way. Players made since are left as they are.
    void customShapesKeepTheirLook()
    {
        QCOMPARE(SkinManager::formatVersion(), 3);
        auto custom = [](QJsonObject props) {
            props["shape"] = "custom";
            return QJsonObject{{"type", "frame"}, {"x", 0}, {"y", 0}, {"w", 100}, {"h", 50}, {"props", props}};
        };
        const QString arc = QStringLiteral("M0 10 A10 10 0 0 1 10 0 Z");
        QJsonObject old = minimalSkin();
        old["version"] = 2;
        old["elements"] = QJsonArray{
            custom({{"path", arc}}),                             // no rule, no viewBox, arcs
            custom({{"path", arc}, {"viewBox", "0 0 10 10"}}),   // a viewBox: measured by it already
            custom({{"path", "M0 0 H10 V10 Z"}}),                // no arcs: measured the same either way
            custom({{"path", arc}, {"fillRule", "nonzero"}, {"viewBox", "0 0 0 10"}}), // its own rule; an empty viewBox
            QJsonObject{{"type", "frame"}, {"props", QJsonObject{{"shape", "cloud"}}}},
        };
        QVERIFY(SkinManager::validate(old).isEmpty());
        QCOMPARE(old["version"].toInt(), 3);
        const auto out = old["elements"].toArray();
        auto props = [&out](int i) { return out.at(i).toObject().value("props").toObject(); };
        QCOMPARE(props(0)["fillRule"].toString(), QStringLiteral("evenodd"));
        QCOMPARE(props(0)["legacyBounds"].toBool(), true);
        QCOMPARE(props(1)["fillRule"].toString(), QStringLiteral("evenodd"));
        QVERIFY(!props(1).contains("legacyBounds"));
        QCOMPARE(props(2)["fillRule"].toString(), QStringLiteral("evenodd"));
        QVERIFY(!props(2).contains("legacyBounds"));
        QCOMPARE(props(3)["fillRule"].toString(), QStringLiteral("nonzero"));
        QCOMPARE(props(3)["legacyBounds"].toBool(), true);
        QVERIFY(!props(4).contains("fillRule"));
        // Brought up once: loading it again changes nothing.
        QJsonObject again = old;
        QVERIFY(SkinManager::validate(again).isEmpty());
        QCOMPARE(again["elements"], old["elements"]);

        // Made with this version: nonzero by default, measured along its arcs.
        QJsonObject now = minimalSkin();
        now["version"] = 3;
        now["elements"] = QJsonArray{custom({{"path", arc}})};
        QVERIFY(SkinManager::validate(now).isEmpty());
        const auto p = now["elements"].toArray().at(0).toObject().value("props").toObject();
        QVERIFY(!p.contains("fillRule"));
        QVERIFY(!p.contains("legacyBounds"));
    }

    // Imported files are data: window settings and resize constraints only keep known values.
    void windowSettingsAreSanitized()
    {
        QJsonObject el{{"type", "text"}, {"name", "T"}, {"x", 10}, {"y", 10}, {"w", 100}, {"h", 20},
                       {"pin", QJsonObject{{"h", "stretch"}, {"v", "sideways"}}}, {"hideBelowW", "wide"}, {"hideBelowH", 90},
                       {"props", QJsonObject{{"text", "{title}"}}}};
        QJsonObject skin{{"format", "necos-miniplayer-skin"}, {"version", 2}, {"meta", QJsonObject{{"name", "Sizes"}}},
                         {"canvas", QJsonObject{{"width", 300}, {"height", 120}}}, {"elements", QJsonArray{el}},
                         {"window", QJsonObject{{"chrome", "explode"}, {"resize", "free"}, {"songChange", "pulse"},
                                                {"clickRipple", "yes"}, {"minWidth", 500}, {"maxWidth", 200},
                                                {"minHeight", -5}, {"maxHeight", 1e9}}}};
        QVERIFY(SkinManager::validate(skin).isEmpty());
        const auto w = skin.value("window").toObject();
        QVERIFY(!w.contains("chrome"));
        QCOMPARE(w.value("resize").toString(), QString("free"));
        QCOMPARE(w.value("songChange").toString(), QString("pulse"));
        QVERIFY(!w.contains("clickRipple"));
        QVERIFY(!w.contains("minWidth") && !w.contains("maxWidth")); // min above max: back to defaults
        QCOMPARE(w.value("minHeight").toDouble(), 40.0);
        QCOMPARE(w.value("maxHeight").toDouble(), 4000.0);
        const auto out = skin.value("elements").toArray().first().toObject();
        QCOMPARE(out.value("pin").toObject(), (QJsonObject{{"h", "stretch"}}));
        QVERIFY(!out.contains("hideBelowW"));
        QCOMPARE(out.value("hideBelowH").toDouble(), 90.0);

        QJsonObject junk = skin;
        junk["window"] = QJsonObject{{"chrome", 3}};
        QVERIFY(SkinManager::validate(junk).isEmpty());
        QVERIFY(!junk.contains("window"));
    }

    void templatesFollowTheLanguage()
    {
        Localization lang(nullptr);
        SkinManager m(nullptr);
        auto nameOf = [&m](const QString &id) {
            for (const auto &v : m.listSkins())
                if (v.toMap().value("id").toString() == id)
                    return v.toMap().value("displayName").toString();
            return QString();
        };
        lang.setLanguage(QStringLiteral("en"));
        QCOMPARE(nameOf("builtin:turntable"), QStringLiteral("Turntable"));
        // English stays English even if something else installed translators for the system language.
        QCOMPARE(QCoreApplication::translate("Templates", "Turntable"), QStringLiteral("Turntable"));
        lang.setLanguage(QStringLiteral("pt_BR"));
        QCOMPARE(nameOf("builtin:turntable"), QStringLiteral("Toca-discos"));
        QCOMPARE(QCoreApplication::translate("Schema", "Album art"), QStringLiteral("Capa do álbum"));
        QCOMPARE(QCoreApplication::translate("EditorPage", "Light"), QStringLiteral("Claro"));
        QCOMPARE(QCoreApplication::translate("Schema", "Light"), QStringLiteral("Fino"));
        // Printed labels have their own translations, separate from the layer names.
        auto keys = [&m] {
            QStringList labels;
            const auto page = QJsonDocument::fromJson(m.loadSkin("builtin:teletext").toUtf8()).object();
            for (const auto &v : page.value("elements").toArray()) {
                const auto el = v.toObject();
                if (el.value("type") == "text" && el.value("click") != "none")
                    labels << el.value("props").toObject().value("text").toString();
            }
            return labels;
        };
        QCOMPARE(keys(), (QStringList{"Voltar", "Tocar", "Pausa", "Próx.", "Curtir"}));
        // Opening a template in the editor: its name and its layers are in the app's language too.
        auto layerNames = [&m](const QString &id) {
            QStringList out;
            const auto obj = QJsonDocument::fromJson(m.loadSkin(id).toUtf8()).object();
            for (const auto &e : obj.value("elements").toArray())
                out << e.toObject().value("name").toString();
            return std::pair{obj.value("meta").toObject().value("name").toString(), out};
        };
        auto [ptName, ptLayers] = layerNames("builtin:turntable");
        QCOMPARE(ptName, QStringLiteral("Toca-discos"));
        QVERIFY2(ptLayers.contains("Título") && ptLayers.contains("Próxima"), qPrintable(ptLayers.join(", ")));
        lang.setLanguage(QStringLiteral("en"));
        QCOMPARE(nameOf("builtin:turntable"), QStringLiteral("Turntable"));
        QCOMPARE(keys(), (QStringList{"Previous", "Play", "Pause", "Next", "Like"}));
        auto [enName, enLayers] = layerNames("builtin:turntable");
        QCOMPARE(enName, QStringLiteral("Turntable"));
        QVERIFY(enLayers.contains("Title") && enLayers.contains("Next"));
        // Your own players keep their names in every language.
        const QString id = m.saveSkin(json(minimalSkin(QStringLiteral("Turntable"))));
        lang.setLanguage(QStringLiteral("pt_BR"));
        QCOMPARE(nameOf(id), QStringLiteral("Turntable"));
        lang.setLanguage(QStringLiteral("en"));
        QVERIFY(m.deleteSkin(id));
    }

    void tooBigToReopen()
    {
        SkinManager m(nullptr);
        auto skin = minimalSkin();
        const QString id = m.saveSkin(json(skin));
        QVERIFY(!id.isEmpty());
        const QString before = m.loadSkin(id);
        skin["id"] = id;
        const QString image = "data:image/png;base64," + QString(14 * 1024 * 1024, 'A');
        skin["assets"] = QJsonObject{{"a", image}, {"b", image}, {"c", image}};
        const QString big = json(skin);
        QSignalSpy saved(&m, &SkinManager::skinSaved);
        QVERIFY(m.saveSkin(big).isEmpty());
        QVERIFY(m.saveError().contains("42.00 MiB"));
        QVERIFY(saved.isEmpty());
        QCOMPARE(m.loadSkin(id), before);
        const auto file = QUrl::fromLocalFile(m.skinsFolder() + "/" + id + ".neco");
        QCOMPARE(m.exportSkin(big, file), m.saveError());
        QCOMPARE(m.loadSkin(id), before);
        QVERIFY(m.deleteSkin(id));
    }

    void validateLimitsCombinedLayerArea()
    {
        auto skin = minimalSkin();
        QJsonArray layers;
        for (int i = 0; i < 20; ++i)
            layers.append(QJsonObject{{"type", "frame"}, {"w", 4000}, {"h", 2500}});
        skin["elements"] = layers;
        QVERIFY(SkinManager::validate(skin).isEmpty());
        layers.append(QJsonObject{{"type", "frame"}, {"w", 1}, {"h", 1}});
        skin["elements"] = layers;
        QVERIFY(!SkinManager::validate(skin).isEmpty());
    }

    void validateRejectsForeign()
    {
        QJsonObject o{{"format", "something-else"}};
        QVERIFY(!SkinManager::validate(o).isEmpty());
        QJsonObject future = minimalSkin();
        future["version"] = 99;
        QVERIFY(!SkinManager::validate(future).isEmpty());
    }

    void validateSanitizes()
    {
        QJsonObject s = minimalSkin(QString(300, QChar('x')));
        auto els = s["elements"].toArray();
        els.append(QJsonObject{{"type", "script"}, {"code", "rm -rf /"}});      // unknown type
        els.append(QJsonObject{{"type", "text"}, {"x", "abc"}, {"w", 1e9}, {"props", "oops"}, {"show", 3}});
        s["elements"] = els;
        s["canvas"] = QJsonObject{{"width", 999999}, {"height", -5}};
        s["assets"] = QJsonObject{
            {"ok.png", "data:image/png;base64,iVBORw0KGgo="},
            {"evil.html", "data:text/html;base64,PHNjcmlwdD4="},
            {"../escape.png", "data:image/png;base64,AAAA"},
            {"font.ttf", "data:font/ttf;base64,AAEAAA=="},
        };
        QVERIFY(SkinManager::validate(s).isEmpty());
        const auto out = s["elements"].toArray();
        QCOMPARE(out.size(), 2);
        const auto text = out.at(1).toObject();
        QCOMPARE(text["x"].toDouble(), 0.0);
        QCOMPARE(text["w"].toDouble(), 4000.0);
        QVERIFY(text["props"].isObject());
        QVERIFY(!text.contains("show"));
        QCOMPARE(s["canvas"].toObject()["width"].toInt(), 2000);
        QCOMPARE(s["canvas"].toObject()["height"].toInt(), 40);
        const auto assets = s["assets"].toObject();
        QVERIFY(assets.contains("ok.png"));
        QVERIFY(assets.contains("font.ttf"));
        QVERIFY(!assets.contains("evil.html"));
        QVERIFY(!assets.contains("../escape.png"));
        QCOMPARE(s["meta"].toObject()["name"].toString().size(), 80);
        QVERIFY(!s["meta"].toObject().contains("sample"));
        for (const auto &[given, kept] : {std::pair<QJsonValue, int>{3, 3}, {99, 7}, {-2, 0}, {"5", 0}}) {
            s["meta"] = QJsonObject{{"name", "x"}, {"sample", given}};
            QVERIFY(SkinManager::validate(s).isEmpty());
            QCOMPARE(s["meta"].toObject()["sample"].toInt(-1), kept);
        }
    }

    // A skin is something people send to each other: no number inside an element may make the
    // player allocate without bound (a dotted bar 0.0003 px thick, ten million particles a beat).
    void elementNumbersAreClamped()
    {
        QJsonArray els{
            QJsonObject{{"type", "progress"}, {"w", 4000}, {"props", QJsonObject{{"style", "dots"}, {"thickness", 0.0003}}}},
            QJsonObject{{"type", "particles"},
                        {"props", QJsonObject{{"rate", 1e6}, {"burstCount", 1e7}, {"speed", -3}, {"size", "1e7"}, {"kind", "hearts"}}}},
            QJsonObject{{"type", "text"}, {"props", QJsonObject{{"size", 1e5}, {"text", "{title}"}, {"someday", 1e300}, {"flag", true}}},
                        {"fx", QJsonObject{{"glow", 7}, {"blur", 1e6}, {"shadowX", -1e9}, {"glowColor", "#ff00ff00"}}},
                        {"react", QJsonObject{{"source", "bass"}, {"scale", 1e6}, {"rotate", QJsonArray{1, 2}}}},
                        {"anim", QJsonObject{{"type", "spin"}, {"speed", 1e9}, {"amount", -5}}}},
            QJsonObject{{"type", "cover"}, {"props", QJsonObject{{"spin", true}, {"spinSeconds", 0.0001}}}},
            QJsonObject{{"type", "frame"}, {"props", QJsonObject{{"shape", "rect"}, {"radius", 9999}, {"sides", 1e6}}},
                        {"follow", QJsonObject{{"source", "position"}, {"x", 1e9}, {"turn", -1e9}, {"size", -3}, {"opacity", -8},
                                               {"from", 0.25}, {"originY", 1.6}}}},
            QJsonObject{{"type", "sticker"}, {"props", QJsonObject{{"look", "halftone"}, {"cell", 0.00001}, {"levels", 1e9}, {"tileHeight", -4}, {"scrollX", 1e9}}},
                        {"follow", "position"}},
        };
        QJsonObject s = minimalSkin();
        s["version"] = 2;
        s["elements"] = els;
        QVERIFY(SkinManager::validate(s).isEmpty());
        const auto out = s["elements"].toArray();
        auto props = [&out](int i, const char *group = "props") { return out.at(i).toObject().value(QLatin1String(group)).toObject(); };
        QCOMPARE(props(0)["thickness"].toDouble(), 0.5);
        QCOMPARE(props(1)["rate"].toDouble(), 120.0);
        QCOMPARE(props(1)["burstCount"].toDouble(), 60.0);
        QCOMPARE(props(1)["speed"].toDouble(), 1.0);
        QVERIFY(!props(1).contains("size")); // a number written as text: dropped, the default is used
        QCOMPARE(props(1)["kind"].toString(), QStringLiteral("hearts"));
        QCOMPARE(props(2)["size"].toDouble(), 400.0);
        QCOMPARE(props(2)["someday"].toDouble(), 10000.0); // unknown fields can't be absurd either
        QCOMPARE(props(2)["flag"].toBool(), true);
        QCOMPARE(props(2, "fx")["glow"].toDouble(), 1.0);
        QCOMPARE(props(2, "fx")["blur"].toDouble(), 80.0);
        QCOMPARE(props(2, "fx")["shadowX"].toDouble(), -400.0);
        QCOMPARE(props(2, "fx")["glowColor"].toString(), QStringLiteral("#ff00ff00"));
        QCOMPARE(props(2, "react")["scale"].toDouble(), 2.0);
        QVERIFY(!props(2, "react").contains("rotate"));
        QCOMPARE(props(2, "react")["source"].toString(), QStringLiteral("bass"));
        QCOMPARE(props(2, "anim")["speed"].toDouble(), 10.0);
        QCOMPARE(props(2, "anim")["amount"].toDouble(), 0.0);
        QCOMPARE(props(3)["spinSeconds"].toDouble(), 0.2);
        QCOMPARE(props(4)["radius"].toDouble(), 9999.0); // pills: far above the editor's 400, but harmless
        QCOMPARE(props(4)["sides"].toDouble(), 64.0);
        QCOMPARE(props(4, "follow")["source"].toString(), QStringLiteral("position"));
        QCOMPARE(props(4, "follow")["x"].toDouble(), 4000.0);
        QCOMPARE(props(4, "follow")["turn"].toDouble(), -36000.0);
        QCOMPARE(props(4, "follow")["size"].toDouble(), 0.0);
        QCOMPARE(props(4, "follow")["opacity"].toDouble(), -1.0);
        QCOMPARE(props(4, "follow")["from"].toDouble(), 0.25);
        QCOMPARE(props(4, "follow")["originY"].toDouble(), 1.6); // a needle may turn below its picture
        QCOMPARE(props(5)["cell"].toDouble(), 1.0);
        QCOMPARE(props(5)["levels"].toDouble(), 64.0);
        QCOMPARE(props(5)["tileHeight"].toDouble(), 0.0);
        QCOMPARE(props(5)["scrollX"].toDouble(), 4000.0);
        QVERIFY(!out.at(5).toObject().contains("follow")); // not something to follow
        QVERIFY(!out.at(0).toObject().contains("follow")); // and nothing is added to a player without it
    }

    // `--render file.neco` goes through the same checks as an import.
    void validateJsonLikeAnImport()
    {
        QJsonObject s = minimalSkin();
        s["elements"] = QJsonArray{QJsonObject{{"type", "particles"}, {"props", QJsonObject{{"burstCount", 1e7}}}},
                                   QJsonObject{{"type", "script"}}};
        QString error;
        const QString clean = SkinManager::validateJson(QJsonDocument(s).toJson(), &error);
        QVERIFY(error.isEmpty());
        const auto obj = QJsonDocument::fromJson(clean.toUtf8()).object();
        QCOMPARE(obj["elements"].toArray().size(), 1);
        QCOMPARE(obj["elements"].toArray().first().toObject()["props"].toObject()["burstCount"].toDouble(), 60.0);
        QVERIFY(SkinManager::validateJson("{ not json", &error).isEmpty());
        QVERIFY(!error.isEmpty());
        QVERIFY(SkinManager::validateJson(R"({"format": "something-else"})", &error).isEmpty());
        QVERIFY(!error.isEmpty());
        QVERIFY(SkinManager::validateJson(QByteArray(41 * 1024 * 1024, ' '), &error).isEmpty());
        QVERIFY(!error.isEmpty());
    }

    // A picture's name that is too long gets cut, never to one that is taken, and its layers go on
    // finding it. In files saved by 1.4 the names were cut and the layers weren't told: healed.
    void longAssetNames()
    {
        const QString head(130, QLatin1Char('a')), red = "data:image/png;base64,UkVE", blue = "data:image/png;base64,QkxVRQ==";
        const auto sticker = [](const QString &name) {
            return QJsonObject{{"type", "sticker"}, {"props", QJsonObject{{"src", "asset:" + name}, {"note", "asset"}}}};
        };
        const auto shownBy = [](const QJsonObject &skin, int i) {
            const QString ref = skin["elements"].toArray().at(i).toObject()["props"].toObject()["src"].toString();
            return ref.size() <= 126 ? skin["assets"].toObject().value(ref.mid(6)).toString() : ref;
        };
        QJsonObject s = minimalSkin();
        s["assets"] = QJsonObject{{head + "1.png", red}, {head + "2.png", blue}, {"short.png", red}};
        s["elements"] = QJsonArray{sticker(head + "1.png"), sticker(head + "2.png"), sticker("short.png")};
        QVERIFY(SkinManager::validate(s).isEmpty());
        QCOMPARE(s["assets"].toObject().size(), 3);
        QCOMPARE(shownBy(s, 0), red);
        QCOMPARE(shownBy(s, 1), blue);
        QCOMPARE(shownBy(s, 2), red);

        QJsonObject old = minimalSkin();
        old["assets"] = QJsonObject{{head.left(120), red}};
        old["elements"] = QJsonArray{sticker(head + "1.png"), sticker(QString(130, QLatin1Char('b')))};
        QVERIFY(SkinManager::validate(old).isEmpty());
        QCOMPARE(shownBy(old, 0), red);
        QVERIFY(shownBy(old, 1).startsWith("asset:bbb")); // a picture that isn't there: left as it was
    }

    // The limits never change a built-in template: every number in them is already in range.
    void builtinNumbersAreUntouched()
    {
        for (const auto &fi : QDir(QStringLiteral(":/skins")).entryInfoList({QStringLiteral("*.neco")}, QDir::Files)) {
            QFile f(fi.filePath());
            QVERIFY(f.open(QIODevice::ReadOnly));
            const auto original = QJsonDocument::fromJson(f.readAll()).object();
            QJsonObject checked = original;
            QVERIFY(SkinManager::validate(checked).isEmpty());
            const auto before = original["elements"].toArray(), after = checked["elements"].toArray();
            QCOMPARE(after.size(), before.size());
            for (qsizetype i = 0; i < before.size(); ++i) {
                for (const char *group : {"props", "fx", "react", "anim", "follow"}) {
                    const QJsonValue v = before.at(i).toObject().value(QLatin1String(group));
                    const QString where = fi.fileName() + ' ' + before.at(i).toObject().value("name").toString() + ' ' + group;
                    QVERIFY2(v.isUndefined() || v.isObject(), qPrintable(where + " is not an object"));
                    if (v.isObject())
                        QVERIFY2(after.at(i).toObject().value(QLatin1String(group)).toObject() == v.toObject(), qPrintable(where));
                }
            }
        }
    }

    void portablePlayerNames()
    {
        SkinManager m(nullptr);
        for (const QString &name : QStringList{"CON", "Aux", "NUL", "prn", "LPT9", "Com1"}) {
            const auto file = m.suggestedFileName(json(minimalSkin(name)));
            QVERIFY(file != name.toLower() + ".neco");
            const auto id = m.saveSkin(json(minimalSkin(name)));
            QCOMPARE(id + ".neco", file);
            QVERIFY(m.deleteSkin(id));
        }
    }

    void saveLoadRoundTrip()
    {
        SkinManager m(nullptr);
        QSignalSpy saved(&m, &SkinManager::skinSaved);
        const QString id = m.saveSkin(json(minimalSkin(QStringLiteral("Café com Música!"))));
        QCOMPARE(id, QStringLiteral("cafe-com-musica")); // accents folded into a safe file name
        QCOMPARE(saved.count(), 1);
        const auto obj = QJsonDocument::fromJson(m.loadSkin(id).toUtf8()).object();
        QCOMPARE(obj["meta"].toObject()["name"].toString(), QStringLiteral("Café com Música!"));
        QCOMPARE(obj["elements"].toArray().size(), 1);

        const QString id2 = m.saveSkin(json(minimalSkin(QStringLiteral("Café com Música!"))));
        QCOMPARE(id2, QStringLiteral("cafe-com-musica-2"));

        // Saving again with the id keeps the same file.
        QJsonObject again = minimalSkin(QStringLiteral("Another name"));
        again["id"] = id;
        QCOMPARE(m.saveSkin(json(again)), id);
    }

    // A save that can't be completed reports it (the editor shows an error) and leaves the file
    // that was there untouched; the same for exports.
    void failedSaveKeepsTheOldFile()
    {
        SkinManager m(nullptr);
        QJsonObject s = minimalSkin(QStringLiteral("Read Only"));
        const QString id = m.saveSkin(json(s));
        QVERIFY(!id.isEmpty());
        const QString dir = m.skinsFolder();
        QFile file(dir + '/' + id + ".neco");
        QVERIFY(file.open(QIODevice::ReadOnly));
        const QByteArray before = file.readAll();
        file.close();
        const auto perms = QFile::permissions(dir);
        QVERIFY(QFile::setPermissions(dir, QFileDevice::ReadOwner | QFileDevice::ExeOwner));
        QFile probe(dir + "/probe");
        if (probe.open(QIODevice::WriteOnly)) { // running as root: permissions don't stop anything
            probe.remove();
            QFile::setPermissions(dir, perms);
            QSKIP("the skins folder stays writable (root?)");
        }
        s["id"] = id;
        s["meta"] = QJsonObject{{"name", "Changed"}};
        QCOMPARE(m.saveSkin(json(s)), QString());
        QVERIFY(!m.exportSkin(json(s), QUrl::fromLocalFile(dir + "/exported.neco")).isEmpty());
        QVERIFY(QFile::setPermissions(dir, perms));
        QVERIFY(file.open(QIODevice::ReadOnly));
        QCOMPARE(file.readAll(), before);
        QVERIFY(!QFile::exists(dir + "/exported.neco"));
        QVERIFY(m.deleteSkin(id));
    }

    void saveBuiltinCreatesCopy()
    {
        SkinManager m(nullptr);
        const QString txt = m.loadSkin("builtin:vu");
        const QString id = m.saveSkin(txt);
        QVERIFY(!id.isEmpty());
        QVERIFY(!m.isBuiltin(id));
        QVERIFY(m.exists(id));
        QVERIFY(m.exists("builtin:vu"));
    }

    void pathTraversalRejected()
    {
        SkinManager m(nullptr);
        QVERIFY(m.loadSkin("../../etc/passwd").isEmpty());
        QVERIFY(m.loadSkin("builtin:../card").isEmpty());
        QVERIFY(m.loadSkin("").isEmpty());
        QVERIFY(!m.deleteSkin("../x"));
        QVERIFY(!m.deleteSkin("builtin:card"));
        QJsonObject evil = minimalSkin();
        evil["id"] = "../../../tmp/pwned";
        const QString id = m.saveSkin(json(evil));
        QVERIFY(!id.contains('/'));
        QVERIFY(!QFile::exists("/tmp/pwned.neco"));
    }

#ifdef Q_OS_UNIX
    void importSkipsDanglingLink()
    {
        SkinManager m(nullptr);
        QTemporaryDir dir;
        const QString link = m.skinsFolder() + "/linked.neco";
        const QString target = dir.filePath("outside");
        QVERIFY(QFile::link(target, link));
        const auto file = QUrl::fromLocalFile(dir.filePath("source.neco"));
        QCOMPARE(m.exportSkin(json(minimalSkin("Linked")), file), QString());
        const auto result = m.importSkin(file);
        QVERIFY(result["ok"].toBool());
        QVERIFY(!QFile::exists(target));
        QVERIFY(QFile::remove(link));
        QVERIFY(m.deleteSkin(result["id"].toString()));
    }
#endif

    void importExport()
    {
        SkinManager m(nullptr);
        QTemporaryDir tmp;
        QJsonObject s = minimalSkin(QStringLiteral("To Share"));
        s["id"] = "do-not-trust-me";
        const QString file = tmp.filePath("share"); // no extension: the app adds .neco
        QCOMPARE(m.exportSkin(json(s), QUrl::fromLocalFile(file)), QString());
        QVERIFY(QFile::exists(file + ".neco"));
        const QString shouted = tmp.filePath("SHARE.NECO"); // (it has one)
        QCOMPARE(m.exportSkin(json(s), QUrl::fromLocalFile(shouted)), QString());
        QVERIFY(QFile::exists(shouted) && !QFile::exists(shouted + ".neco"));
        QFile exportedFile(file + ".neco");
        QVERIFY(exportedFile.open(QIODevice::ReadOnly));
        const auto exported = QJsonDocument::fromJson(exportedFile.readAll()).object();
        QVERIFY(!exported.contains("id"));

        const auto r = m.importSkin(QUrl::fromLocalFile(file + ".neco"));
        QVERIFY(r["ok"].toBool());
        QCOMPARE(r["name"].toString(), QStringLiteral("To Share"));
        QVERIFY(r["id"].toString() != "do-not-trust-me");

        QFile junk(tmp.filePath("junk.neco"));
        QVERIFY(junk.open(QIODevice::WriteOnly));
        junk.write("this is not json");
        junk.close();
        QVERIFY(!m.importSkin(QUrl::fromLocalFile(junk.fileName()))["ok"].toBool());
        QVERIFY(!m.importSkin(QUrl::fromLocalFile(tmp.filePath("missing.neco")))["ok"].toBool());
        QCOMPARE(m.suggestedFileName(json(s)), QStringLiteral("to-share.neco"));
    }

    void duplicateAndDelete()
    {
        SkinManager m(nullptr);
        const QString id = m.duplicateSkin("builtin:dusk");
        QVERIFY(!id.isEmpty());
        const auto obj = QJsonDocument::fromJson(m.loadSkin(id).toUtf8()).object();
        QVERIFY(obj["meta"].toObject()["name"].toString().endsWith("(copy)"));
        m.setActiveSkinId(id);
        QCOMPARE(m.activeSkinId(), id);
        QVERIFY(m.deleteSkin(id));
        QVERIFY(!m.exists(id));
        QCOMPARE(m.activeSkinId(), SkinManager::kDefaultSkin); // deleting the active one falls back to the default
    }

    void activeSkinPersists()
    {
        {
            SkinManager m(nullptr);
            m.setActiveSkinId("does-not-exist");
            QVERIFY(m.activeSkinId() != "does-not-exist");
            m.setActiveSkinId("builtin:vu");
        }
        SkinManager again(nullptr);
        QCOMPARE(again.activeSkinId(), QStringLiteral("builtin:vu"));
        again.setActiveSkinId(SkinManager::kDefaultSkin);
    }

    // A fresh start stars nothing for you ("Yours" holds just the player in use); the player's menu
    // offers a few built-in suggestions until you star your own.
    void nothingStarredAtFirst()
    {
        const QVariant before = QSettings().value(QStringLiteral("skin/favorites"));
        QSettings().remove(QStringLiteral("skin/favorites"));
        {
            SkinManager m(nullptr);
            QVERIFY(m.favorites().isEmpty());
            for (const auto &v : m.listSkins())
                QVERIFY(!v.toMap().value(QStringLiteral("favorite")).toBool());
            QVERIFY(!SkinManager::suggestedPlayers().isEmpty());
            for (const auto &id : SkinManager::suggestedPlayers())
                QVERIFY2(m.exists(id), qPrintable(id));
        }
        if (before.isValid())
            QSettings().setValue(QStringLiteral("skin/favorites"), before);
    }

    // A player whose file got broken (or replaced by junk) is no longer "there": it can't become
    // the active one, and if it already was, the app starts with the default instead of nothing.
    void brokenActiveSkinFallsBack()
    {
        QString id;
        {
            SkinManager m(nullptr);
            id = m.saveSkin(json(minimalSkin(QStringLiteral("Soon Broken"))));
            m.setActiveSkinId(id);
            QCOMPARE(m.activeSkinId(), id);
            QFile f(m.skinsFolder() + '/' + id + ".neco");
            QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
            f.write("{\"format\": \"necos-miniplayer-skin\", \"elem");
            f.close();
            QVERIFY(!m.exists(id));
            QVERIFY(m.hasFile(id)); // still there: the app shows the default meanwhile, but keeps it picked
            QVERIFY(m.loadSkin(id).isEmpty());
            m.setActiveSkinId(SkinManager::kDefaultSkin);
            m.setActiveSkinId(id); // refused: it can't be loaded
            QCOMPARE(m.activeSkinId(), SkinManager::kDefaultSkin);
            QSettings().setValue(QStringLiteral("skin/active"), id); // as if it broke while active
        }
        SkinManager again(nullptr);
        QCOMPARE(again.activeSkinId(), SkinManager::kDefaultSkin);
        QCOMPARE(again.defaultSkinId(), SkinManager::kDefaultSkin);
        QVERIFY(again.deleteSkin(id));
        QVERIFY(!again.hasFile(id));
        QVERIFY(again.hasFile(SkinManager::kDefaultSkin));
        QVERIFY(!again.hasFile(QStringLiteral("../escape")));
    }

    void assets()
    {
        SkinManager m(nullptr);
        QTemporaryDir tmp;
        QImage img(64, 32, QImage::Format_ARGB32);
        img.fill(Qt::red);
        QVERIFY(img.save(tmp.filePath("kitty.png")));
        const auto a = m.fileToAsset(QUrl::fromLocalFile(tmp.filePath("kitty.png")));
        QVERIFY(a["ok"].toBool());
        QCOMPARE(a["kind"].toString(), QStringLiteral("image"));
        QCOMPARE(a["width"].toInt(), 64);
        QCOMPARE(a["height"].toInt(), 32);
        QVERIFY(a["data"].toString().startsWith("data:image/png;base64,"));

        const QUrl url = m.assetUrl(a["data"].toString());
        QVERIFY(url.isLocalFile());
        QVERIFY(QFile::exists(url.toLocalFile()));
        QCOMPARE(QImage(url.toLocalFile()).size(), QSize(64, 32));
        QCOMPARE(m.assetUrl(a["data"].toString()), url); // cache
        QVERIFY(m.assetUrl("data:text/html;base64,PHA+").isEmpty());
        QVERIFY(m.assetUrl("javascript:alert(1)").isEmpty());

        QFile txt(tmp.filePath("note.txt"));
        QVERIFY(txt.open(QIODevice::WriteOnly));
        txt.write("hi");
        txt.close();
        QVERIFY(!m.fileToAsset(QUrl::fromLocalFile(txt.fileName()))["ok"].toBool());
    }

    // Unpacked images nobody asked for in a month are cleaned up when the app starts; the ones in
    // use are kept fresh.
    void oldAssetsAreCleanedUp()
    {
        const QString cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/necos-miniplayer/assets";
        QDir().mkpath(cache);
        auto make = [&cache](const QString &name, int daysOld) {
            QFile f(cache + '/' + name);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write("x");
            f.flush(); // (or closing it would date it today again)
            QVERIFY(f.setFileTime(QDateTime::currentDateTime().addDays(-daysOld), QFileDevice::FileModificationTime));
        };
        const QString old = QString(40, 'a') + ".png";
        make(old, 40);
        make("notes.png", 40);
        make("recent.png", 3);
        QString inUse;
        {
            SkinManager m(nullptr);
            QVERIFY(!QFile::exists(cache + "/" + old));
            QVERIFY(QFile::exists(cache + "/notes.png"));
            QVERIFY(QFile::exists(cache + "/recent.png"));
            inUse = m.assetUrl("data:image/png;base64,iVBORw0KGgo=").toLocalFile();
            QVERIFY(QFile::exists(inUse));
            QFile f(inUse);
            QVERIFY(f.open(QIODevice::Append));
            QVERIFY(f.setFileTime(QDateTime::currentDateTime().addDays(-60), QFileDevice::FileModificationTime));
        }
        {
            SkinManager m(nullptr); // the 60-day-old file goes...
            QVERIFY(!QFile::exists(inUse));
            QVERIFY(QFile::exists(m.assetUrl("data:image/png;base64,iVBORw0KGgo=").toLocalFile())); // ...and comes back on use
        }
    }

    // A full disk, or a cache folder that can't be written: players still get their pictures.
    void picturesWithoutACacheFolder()
    {
        const QString cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/necos-miniplayer/assets";
        QVERIFY(QDir(cache).removeRecursively());
        QFile inTheWay(cache); // (a file where the folder should be: nobody can write in there, not even root)
        QVERIFY(inTheWay.open(QIODevice::WriteOnly));
        inTheWay.close();
        QString path;
        {
            SkinManager m(nullptr);
            const QUrl url = m.assetUrl("data:image/png;base64,iVBORw0KGgo=");
            path = url.toLocalFile();
            QFile f(path);
            QVERIFY(f.open(QIODevice::ReadOnly));
            QCOMPARE(f.readAll(), QByteArray::fromBase64("iVBORw0KGgo="));
            QCOMPARE(m.assetUrl("data:image/png;base64,iVBORw0KGgo="), url);
        }
        QVERIFY(!QFile::exists(path)); // nothing is left behind
        QVERIFY(inTheWay.remove());
    }

    // The gallery re-reads a player only when its file changed.
    void listNoticesChangedFiles()
    {
        SkinManager m(nullptr);
        const QString id = m.saveSkin(json(minimalSkin(QStringLiteral("Before"))));
        auto nameOf = [&m, &id] {
            for (const auto &v : m.listSkins())
                if (v.toMap().value("id").toString() == id)
                    return v.toMap().value("name").toString();
            return QString();
        };
        QCOMPARE(nameOf(), QStringLiteral("Before"));
        QFile f(m.skinsFolder() + '/' + id + ".neco");
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write(QJsonDocument(minimalSkin(QStringLiteral("After a while"))).toJson());
        f.close();
        QCOMPARE(nameOf(), QStringLiteral("After a while"));
        QVERIFY(m.deleteSkin(id));
        QCOMPARE(nameOf(), QString());
    }

    // A file copied in with the original time and size can hold a different player.
    void replacedWithSameTimeAndSize()
    {
        SkinManager m(nullptr);
        const QString path = m.skinsFolder() + "/replacement.neco";
        const QDateTime when = QDateTime::currentDateTimeUtc().addDays(-1);
        auto replace = [&](const QString &name) {
            bool done = false;
            for (int n = 0; n < 10 && !done; ++n) { // (Windows may hold the one before for a moment)
                QSaveFile f(path);
                QVERIFY(f.open(QIODevice::WriteOnly));
                QVERIFY(f.write(json(minimalSkin(name)).toUtf8()) > 0);
                QVERIFY(f.flush());
                QVERIFY(f.setFileTime(when, QFileDevice::FileModificationTime));
                done = f.commit();
                if (!done)
                    QThread::msleep(20);
            }
            QVERIFY(done);
        };
        auto listed = [&] {
            for (const auto &v : m.listSkins())
                if (v.toMap().value("id") == "replacement")
                    return v.toMap();
            return QVariantMap();
        };
        replace("First");
        const auto first = listed();
        QCOMPARE(first.value("name").toString(), "First");
        QTest::qWait(30);
        replace("Other");
        const auto other = listed();
        QCOMPARE(other.value("name").toString(), "Other");
        QVERIFY(other.value("stamp") != first.value("stamp"));
        QVERIFY(m.deleteSkin("replacement"));
    }

    void animatedGifsBecomeAssets()
    {
        // Small animated GIFs shipped with the tests (tests/data).
        const QString dir = qEnvironmentVariable("NECO_TEST_DATA");
        if (dir.isEmpty())
            QSKIP("NECO_TEST_DATA is not set");
        QVERIFY(!QDir(dir).entryList({"*.gif"}).isEmpty());
        SkinManager m(nullptr);
        for (const auto &name : QDir(dir).entryList({"*.gif"})) {
            const auto a = m.fileToAsset(QUrl::fromLocalFile(dir + '/' + name));
            QVERIFY2(a["ok"].toBool(), qPrintable(name));
            QCOMPARE(a["kind"].toString(), QStringLiteral("image"));
            QVERIFY(a["data"].toString().startsWith("data:image/gif;base64,"));
            QVERIFY(a["width"].toInt() > 0);
        }
    }

    void svgImport()
    {
        const QByteArray svg =
            "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 100 50\">"
            "<defs><clipPath id=\"c\"><rect width=\"1\" height=\"1\"/></clipPath></defs>"
            "<path d=\"M0 0 L10 0 L10 10 Z\"/>"
            "<g transform=\"translate(20, 5)\"><rect x=\"0\" y=\"0\" width=\"10\" height=\"10\" rx=\"2\"/></g>"
            "<circle cx=\"50\" cy=\"25\" r=\"5\"/>"
            "<polygon points=\"60,0 70,10 60,10\"/>"
            "</svg>";
        const auto r = SkinManager::svgToPath(svg);
        QVERIFY(r["ok"].toBool());
        QCOMPARE(r["viewBox"].toString(), QStringLiteral("0 0 100 50"));
        const QString d = r["path"].toString();
        QVERIFY(d.startsWith("M0 0 L10 0"));
        QVERIFY(d.contains("M22 5"));          // rect moved by the <g> translate
        QVERIFY(d.contains("A5 5 0 1 1 55 25"));  // circle
        QVERIFY(d.contains("M60 0 L70 10 L60 10 Z"));
        QVERIFY(!d.contains("H1 V1"));         // the clipPath rect is ignored
        QCOMPARE(r["fillRule"].toString(), QStringLiteral("nonzero")); // SVG's own default
        const auto holes = SkinManager::svgToPath("<svg viewBox=\"0 0 10 10\"><path fill-rule=\"evenodd\" d=\"M0 0 H9 V9 Z\"/></svg>");
        QCOMPARE(holes["fillRule"].toString(), QStringLiteral("evenodd"));

        QVERIFY(!SkinManager::svgToPath("<svg xmlns=\"http://www.w3.org/2000/svg\"></svg>")["ok"].toBool());
        QVERIFY(!SkinManager::svgToPath("<svg><path d=")["ok"].toBool());
        const auto warn = SkinManager::svgToPath("<svg viewBox=\"0 0 10 10\"><path transform=\"rotate(45)\" d=\"M0 0 H5 V5 Z\"/></svg>");
        QVERIFY(warn["ok"].toBool());
        QVERIFY(!warn["warning"].toString().isEmpty());
    }

    // A file that another program reads at that moment (an antivirus, OBS) is replaced once it lets go.
    void writesAFileBeingRead()
    {
        QTemporaryDir dir;
        const QString path = dir.filePath("song.txt");
        auto text = [&] {
            QFile f(path);
            return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
        };
        QVERIFY(writeWholeFile(path, "one"));
        QFile reader(path);
        QVERIFY(reader.open(QIODevice::ReadOnly));
        std::thread other([&] {
            QThread::msleep(50);
            reader.close();
        });
        const bool written = writeWholeFile(path, "two");
        other.join();
        QVERIFY(written);
        QCOMPARE(text(), QByteArray("two"));
        QVERIFY(!writeWholeFile(dir.filePath("no such folder/song.txt"), "three"));
    }

    void oddFilenamesNormalized()
    {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/necos-miniplayer/skins";
        QDir().mkpath(dir);
        QFile f(dir + "/My New Skin.neco");
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write(QJsonDocument(minimalSkin(QStringLiteral("Dropped in the folder"))).toJson());
        f.close();
        SkinManager m(nullptr);
        bool found = false;
        for (const auto &v : m.listSkins()) {
            const auto map = v.toMap();
            if (map["name"].toString() == "Dropped in the folder") {
                found = true;
                QVERIFY(!m.loadSkin(map["id"].toString()).isEmpty());
            }
        }
        QVERIFY(found);
    }
};

QTEST_GUILESS_MAIN(TstSkins)
#include "tst_skins.moc"
