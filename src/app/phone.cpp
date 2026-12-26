// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "phone.h"

#include "adapters.h"
#include "firmware.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QStandardPaths>

#include <set>

Phone::Phone(Session &session, const QString &translations, QObject *parent)
    : QObject(parent), session_(session),
      settings_(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation) + "/settings.conf", QSettings::IniFormat),
      translations_(translations)
{
    useLanguage(savedLanguage());
    session_.setSearchFolders(folders());
    session_.setReconnecting(true);
    timer_.setInterval(1000);
    connect(&timer_, &QTimer::timeout, this, &Phone::look);
    timer_.start();
    look();
}

QStringList Phone::folders()
{
    return {QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation),
            QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)};
}

void Phone::useLanguage(const QString &code)
{
    const QString now = !code.isEmpty() ? code : QLocale::system().language() == QLocale::German ? "de" : "en";
    if (now == language_)
        return;
    QCoreApplication::removeTranslator(&translator_);
    if (now != "de" && translator_.load(translations_ + "/" + now + ".qm"))
        QCoreApplication::installTranslator(&translator_);
    language_ = now;
    session_.languageChanged();
    emit languageChanged();
}

void Phone::chooseLanguage(const QString &code)
{
    settings_.setValue("language", code);
    useLanguage(code);
}

void Phone::setFrequency(int kHz)
{
    settings_.setValue("frequency", kHz);
    emit frequencyChanged();
}

// Only reads what the kernel knows, no device is opened.
void Phone::look()
{
    static const std::set<QString> known = [] {
        const auto id = [](int vid, int pid) { return QString("%1:%2").arg(vid, 4, 16, QChar('0')).arg(pid, 4, 16, QChar('0')); };
        std::set<QString> s{id(properprobe::SambaVid, properprobe::SambaPid)};
        for (const auto &t : properprobe::adapterTypes())
            s.insert(t.pid ? id(t.vid, t.pid) : id(t.vid, 0).left(5)); // 0: all of this maker
        return s;
    }();
    const auto text = [](const QString &file) {
        QFile f(file);
        return f.open(QIODevice::ReadOnly) ? QString::fromLatin1(f.readAll().trimmed()) : QString();
    };
    QStringList now;
    const QDir usb("/sys/bus/usb/devices");
    for (const QString &d : usb.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString dir = usb.filePath(d), vid = text(dir + "/idVendor");
        if (vid.isEmpty())
            continue;
        const QString id = vid + ":" + text(dir + "/idProduct");
        if (known.count(id) || known.count(vid + ":"))
            now << id + " " + d + " " + text(dir + "/devnum");
    }
    const bool settled = now == seen_; // the access rights come a moment later
    const bool before = present();
    seen_ = now;
    if (before != present())
        emit presentChanged();
    if (settled && now != listed_ && session_.state() == "idle" && !session_.busy()
        && !qobject_cast<PinSearch *>(session_.pinSearch())->busy() && !qobject_cast<FirmwareUpdate *>(session_.firmware())->busy())
        refresh();
}

void Phone::refresh()
{
    listed_ = seen_;
    session_.refreshAdapters();
    qobject_cast<PinSearch *>(session_.pinSearch())->refresh();
    qobject_cast<FirmwareUpdate *>(session_.firmware())->refresh();
}

QVariantList Phone::files(const QString &patterns) const
{
    QStringList found;
    for (const QString &folder : folders()) {
        QDirIterator it(folder, patterns.split(' '), QDir::Files, QDirIterator::Subdirectories);
        for (int n = 0; it.hasNext() && n < 2000; ++n)
            found << it.next();
    }
    found.sort(Qt::CaseInsensitive);
    found.removeDuplicates();
    QVariantList l;
    const QString home = QDir::homePath() + "/";
    for (const QString &f : found) {
        QString folder = QFileInfo(f).path();
        if (folder.startsWith(home))
            folder.remove(0, home.size());
        l << QVariantMap{{"path", f}, {"url", QUrl::fromLocalFile(f)}, {"name", QFileInfo(f).fileName()}, {"folder", folder}};
    }
    return l;
}

QUrl Phone::newFile(const QString &name, const QString &ending) const
{
    QString file = name.trimmed();
    file.replace('/', '-');
    while (file.startsWith('.')) // would be hidden
        file.remove(0, 1);
    if (!file.endsWith(ending, Qt::CaseInsensitive))
        file += ending;
    return QUrl::fromLocalFile(folders().first() + "/" + file);
}

QString Phone::freshName(const QString &what) const
{
    return "properprobe-" + QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss") + "-" + what;
}

bool Phone::exists(const QUrl &file) const { return QFileInfo::exists(file.toLocalFile()); }

QList<int> Phone::changedPins() const
{
    QList<int> l;
    const QAbstractItemModel *m = session_.pins()->sourceModel();
    for (int row = 0; row < m->rowCount(); ++row)
        if (m->data(m->index(row, 0), PinModel::CountRole).toULongLong() > 0)
            l << row;
    return l;
}
