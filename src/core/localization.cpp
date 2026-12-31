#include "localization.h"

#include <QCoreApplication>
#include <QJSEngine>
#include <QLibraryInfo>
#include <QLocale>
#include <QQmlEngine>
#include <QSettings>
#include <QTextBoundaryFinder>

Localization *Localization::s_instance = nullptr;

Localization *Localization::create(QQmlEngine *engine, QJSEngine *)
{
    if (!s_instance)
        new Localization(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    if (!s_instance->m_engine)
        s_instance->setEngine(engine);
    return s_instance;
}

Localization::Localization(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    // Until a language is picked in Settings, the app speaks the system's (when it knows it).
    m_language = QSettings().value(QStringLiteral("app/language"), systemLanguage()).toString();
    apply();
}

QString Localization::systemLanguage()
{
    return languageFor(QLocale::system().uiLanguages());
}

QString Localization::languageFor(const QStringList &uiLanguages)
{
    // The first language the user listed that the app speaks; English otherwise.
    for (const QString &l : uiLanguages) {
        if (l.startsWith(QLatin1String("pt"), Qt::CaseInsensitive))
            return QStringLiteral("pt_BR");
        if (l.startsWith(QLatin1String("en"), Qt::CaseInsensitive))
            return QStringLiteral("en");
    }
    return QStringLiteral("en");
}

Localization::~Localization()
{
    if (s_instance == this)
        s_instance = nullptr;
}

QVariantList Localization::languages() const
{
    return {
        QVariantMap{{QStringLiteral("code"), QStringLiteral("en")}, {QStringLiteral("name"), QStringLiteral("English")}},
        QVariantMap{{QStringLiteral("code"), QStringLiteral("pt_BR")}, {QStringLiteral("name"), QStringLiteral("Português (Brasil)")}},
    };
}

void Localization::setEngine(QQmlEngine *engine)
{
    m_engine = engine;
}

QStringList Localization::letters(const QString &text)
{
    QStringList out;
    QTextBoundaryFinder finder(QTextBoundaryFinder::Grapheme, text);
    for (qsizetype from = 0, to; (to = finder.toNextBoundary()) > 0; from = to)
        out << text.mid(from, to - from);
    return out;
}

void Localization::setLanguage(const QString &code)
{
    if (code == m_language)
        return;
    m_language = code;
    QSettings().setValue(QStringLiteral("app/language"), code);
    apply();
    emit languageChanged();
    if (m_engine)
        m_engine->retranslate();
}

void Localization::apply()
{
    QCoreApplication::removeTranslator(&m_english);
    QCoreApplication::removeTranslator(&m_appTranslator);
    QCoreApplication::removeTranslator(&m_qtTranslator);
    if (m_language == QLatin1String("en") || m_language.isEmpty()) {
        QCoreApplication::installTranslator(&m_english);
        return;
    }
    if (m_appTranslator.load(QStringLiteral(":/i18n/necos_%1.qm").arg(m_language)))
        QCoreApplication::installTranslator(&m_appTranslator);
    // Qt's own strings (standard dialog buttons and so on).
    if (m_qtTranslator.load(QStringLiteral("qtbase_%1").arg(m_language), QLibraryInfo::path(QLibraryInfo::TranslationsPath)))
        QCoreApplication::installTranslator(&m_qtTranslator);
}
