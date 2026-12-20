// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "items.h"

#include <sailfishapp.h>

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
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
    const QCommandLineOption demo("demo", "Start with the simulated board."), connectNow("connect", "Connect to the J-Link."),
        page("page", "Open this page: Pins, Waves, Chip, Bsdl or Settings.", "name"),
        waves("waves", "Show these pins as waveforms, separated by commas.", "pins"),
        pinNumber("pin", "Choose this pin on the page Chip.", "number"),
        assign("assign", "Give this BSDL file to a chip 3 seconds after the start.", "chip=file"),
        language("language", "Language for this start: de or en.", "code"),
        shot("screenshot", "Save a picture after --delay seconds and quit.", "file"),
        delay("delay", "Seconds before --screenshot.", "seconds", "5");
    args.addOptions({demo, connectNow, page, waves, pinNumber, assign, language, shot, delay});
    args.process(*app);

    Probe probe(SailfishApp::pathTo("translations").toLocalFile());
    if (args.isSet(language))
        probe.useLanguage(args.value(language));
    qmlRegisterType<WaveItem>("ProperProbe", 1, 0, "WaveItem");
    qmlRegisterType<PackageItem>("ProperProbe", 1, 0, "PackageItem");

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty("Probe", &probe);
    view->rootContext()->setContextProperty("startPage", args.value(page));
    view->rootContext()->setContextProperty("startPin", args.value(pinNumber));
    view->setSource(SailfishApp::pathTo("qml/main.qml"));
    view->showFullScreen();
    const QStringList shown = args.value(waves).split(',', QString::SkipEmptyParts);
    QObject::connect(&probe, &Probe::pinsReset, &probe, [&] {
        for (int i = 0; i < probe.pinCount(); ++i)
            if (shown.contains(probe.pin(i).name()) && !probe.hasWave(i))
                probe.toggleWave(i);
    });
    if (args.isSet(demo))
        probe.openDemo();
    else if (args.isSet(connectNow))
        probe.connectJlink();
    if (args.isSet(assign))
        QTimer::singleShot(3000, &probe, [&] {
            probe.assignBsdl(args.value(assign).section('=', 0, 0).toInt(), args.value(assign).section('=', 1));
        });
    if (args.isSet(shot))
        QTimer::singleShot(int(args.value(delay).toDouble() * 1000), app.data(), [&] {
            qInfo("%s, %.0f samples/s, %s", qPrintable(probe.state()), probe.rate(), qPrintable(probe.status()));
            app->exit(view->grabWindow().save(args.value(shot)) ? 0 : 1);
        });
    const int result = app->exec();
    view.reset(); // before the objects it shows
    return result;
}
