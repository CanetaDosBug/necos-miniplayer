#pragma once

#include <QObject>
#include <QPointer>
#include <QTranslator>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class QJSEngine;
class QQmlEngine;

// Answers every lookup with the English source text. Installed last when English is chosen, so
// the app stays English even where desktop libraries pre-load Qt's own translations for the
// system language (KDE does this through KI18n).
class SourceTextTranslator : public QTranslator
{
public:
    using QTranslator::QTranslator;
    QString translate(const char *, const char *sourceText, const char * = nullptr, int = -1) const override
    {
        return QString::fromUtf8(sourceText);
    }
    bool isEmpty() const override { return false; }
};

// UI language. English is the source language; other languages ship as compiled-in .qm files.
class Localization : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Lang)
    QML_SINGLETON
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(QVariantList languages READ languages CONSTANT)

public:
    // No default argument on purpose: a default-constructible singleton would make QML create a
    // second instance instead of calling create() (see the other singletons too).
    explicit Localization(QObject *parent);
    ~Localization() override;
    static Localization *instance() { return s_instance; }
    static Localization *create(QQmlEngine *, QJSEngine *);

    QString language() const { return m_language; }
    void setLanguage(const QString &code); // "en", "pt_BR"
    QVariantList languages() const;        // [{code, name}]
    // The app language that matches the system's (pt* → pt_BR, otherwise en), used until the
    // user picks one; languageFor() does it for a given list of UI languages (most wanted first).
    static QString systemLanguage();
    static QString languageFor(const QStringList &uiLanguages);
    void setEngine(QQmlEngine *engine);    // so switching language retranslates the live UI
    // A text in the letters people see: an emoji or an accented letter is one, however it is stored.
    Q_INVOKABLE static QStringList letters(const QString &text);

signals:
    void languageChanged();

private:
    void apply();

    static Localization *s_instance;
    QString m_language = QStringLiteral("en");
    QTranslator m_appTranslator;
    QTranslator m_qtTranslator;
    SourceTextTranslator m_english;
    QPointer<QQmlEngine> m_engine;
};
