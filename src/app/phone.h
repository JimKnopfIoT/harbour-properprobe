// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once
#include "session.h"

#include <QTranslator>

// What the phone needs besides the session: files in the folders that the
// sandbox opens, the language, and adapters that are noticed by themselves.
class Phone : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool present READ present NOTIFY presentChanged) // an adapter is plugged in
    Q_PROPERTY(QString language READ language NOTIFY languageChanged)
    Q_PROPERTY(int frequency READ frequency WRITE setFrequency NOTIFY frequencyChanged) // kHz
public:
    Phone(Session &session, const QString &translations, QObject *parent = nullptr);

    bool present() const { return !seen_.isEmpty(); }
    QString language() const { return language_; }
    int frequency() const { return settings_.value("frequency", 4000).toInt(); }
    void setFrequency(int kHz);
    void useLanguage(const QString &code);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void openAdapter(const QString &id, const QString &serial) { session_.openAdapter(id, serial, frequency() * 1000.0); }
    // Files like "*.bsd *.bsdl", as maps with path, url, name and folder.
    Q_INVOKABLE QVariantList files(const QString &patterns) const;
    // Pins whose level has changed since the recording began.
    Q_INVOKABLE QList<int> changedPins() const;
    // A file in the documents folder, and a name for it that is not taken yet.
    Q_INVOKABLE QUrl newFile(const QString &name, const QString &ending) const;
    Q_INVOKABLE QString freshName(const QString &what) const;
    Q_INVOKABLE bool exists(const QUrl &file) const;
    Q_INVOKABLE void chooseLanguage(const QString &code); // de, en or empty for the system
    Q_INVOKABLE QString savedLanguage() const { return settings_.value("language").toString(); }

signals:
    void presentChanged();
    void languageChanged();
    void frequencyChanged();

private:
    void look();
    static QStringList folders();

    Session &session_;
    QSettings settings_;
    QString translations_, language_;
    QTranslator translator_;
    QStringList seen_, listed_; // plugged in, and when the adapters were last listed
    QTimer timer_;
};
