// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "items.h"
#include "phone.h"

#include <sailfishapp.h>

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
#include <QScreen>
#include <QStandardPaths>
#include <QTimer>
#include <QtQml>

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    // As in the desktop file: the sandbox only opens these folders.
    app->setOrganizationName("io.github.jimknopfiot");
    app->setApplicationName("properprobe");
    app->setApplicationVersion(APP_VERSION);

    QCommandLineParser args;
    args.addHelpOption();
    args.addVersionOption();
    const QCommandLineOption demo("demo", "Start with the simulated board."), connectNow("connect", "Connect to the first adapter."),
        page("page", "Open this page: Pins, Waves, Chip, PinSearch and so on.", "name"),
        waves("waves", "Show these pins as waveforms, separated by commas; none first removes the others.", "pins"),
        pinNumber("pin", "Choose this pin on the page Chip or Line, this search on the page PinSearch, or \"active\" on the page Waves.", "number"),
        project("project", "Load this project.", "file"),
        assign("assign", "Give this BSDL file to a chip 3 seconds after the start.", "chip=file"),
        extest("extest", "Drive the pins of this chip 3 seconds after the start.", "chip"),
        language("language", "Language for this start: de or en.", "code"),
        landscape("landscape", "Turn the page for --screenshot."),
        scroll("scroll", "Scroll the page down by this many pixels.", "pixels", "0"),
        shot("screenshot", "Save a picture after --delay seconds and quit.", "file"),
        delay("delay", "Seconds before --screenshot.", "seconds", "5");
    args.addOptions({demo, connectNow, page, waves, pinNumber, project, assign, extest, language, landscape, scroll, shot, delay});
    args.process(*app);

    // The sandbox keeps only this folder.
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation));
    Session session;
    Phone phone(session, SailfishApp::pathTo("translations").toLocalFile());
    if (args.isSet(language))
        phone.useLanguage(args.value(language));
    qRegisterMetaType<PinFilter *>();
    qRegisterMetaType<WaveModel *>();
    qRegisterMetaType<PinRoles *>();
    qmlRegisterType<WaveItem>("ProperProbe", 1, 0, "WaveItem");
    qmlRegisterType<PackageItem>("ProperProbe", 1, 0, "PackageItem");

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty("session", &session);
    view->rootContext()->setContextProperty("phone", &phone);
    view->rootContext()->setContextProperty("startPage", args.value(page));
    view->rootContext()->setContextProperty("startScroll", args.isSet(shot) ? args.value(scroll).toInt() : -1);
    view->rootContext()->setContextProperty("startLandscape", args.isSet(landscape));
    view->rootContext()->setContextProperty("startPin", args.value(pinNumber));
    view->setSource(SailfishApp::pathTo("qml/main.qml"));
    if (args.isSet(shot)) { // never shown, so that the screen may be off or locked
        view->resize(app->primaryScreen()->size());
        view->create();
    } else {
        view->showFullScreen();
    }
    const QStringList shown = args.value(waves).split(',', QString::SkipEmptyParts);
    QObject::connect(session.pins(), &PinFilter::modelReset, &session, [&] {
        // The session puts its own rows back first.
        QTimer::singleShot(0, &session, [&] {
            if (shown.value(0) == "none")
                session.clearWaves();
            for (const QString &name : shown)
                if (const int i = session.findPin(name); i >= 0 && !session.waves()->hasPin(i))
                    session.toggleWave(i);
        });
    });
    if (args.isSet(demo)) {
        session.openDemo();
    } else if (args.isSet(project)) {
        session.loadProject(QUrl::fromLocalFile(args.value(project)));
    } else if (args.isSet(connectNow)) {
        phone.refresh();
        const QVariantMap first = session.adapters().value(0).toMap();
        phone.openAdapter(first["id"].toString(), first["serial"].toString());
    }
    if (args.isSet(assign))
        QTimer::singleShot(3000, &session, [&] {
            session.assignBsdl(args.value(assign).section('=', 0, 0).toInt(), QUrl::fromLocalFile(args.value(assign).section('=', 1)));
        });
    if (args.isSet(extest))
        QTimer::singleShot(3000, &session, [&] { session.setInstruction(args.value(extest).toInt(), "EXTEST"); });
    if (args.isSet(shot))
        QTimer::singleShot(int(args.value(delay).toDouble() * 1000), app.data(), [&] {
            qInfo("%s, %.0f samples/s, %s", qPrintable(session.state()), session.rate(), qPrintable(session.status()));
            // A page has to be laid out before it can scroll. Canvases stay empty in a second picture.
            const bool scrolled = args.value(scroll).toInt() > 0;
            if (scrolled)
                view->grabWindow();
            QTimer::singleShot(scrolled ? 1500 : 0, app.data(), [&] { app->exit(view->grabWindow().save(args.value(shot)) ? 0 : 1); });
        });
    const int result = app->exec();
    view.reset(); // before the objects it shows
    return result;
}
