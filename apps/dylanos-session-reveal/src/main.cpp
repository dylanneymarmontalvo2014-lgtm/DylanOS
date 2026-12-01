#include "WakeMonitor.h"

#include <QCommandLineOption>
#include <QCommandLineParser>
#include <QGuiApplication>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("dylanos-reveal-daemon"));
    app.setOrganizationName(QStringLiteral("DylanOS"));
    app.setQuitOnLastWindowClosed(false);

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Monitor de encendido de pantalla y revelación del escritorio DylanOS"));
    parser.addHelpOption();
    QCommandLineOption triggerOnce(QStringLiteral("trigger-once"),
                                   QStringLiteral("Dispara una revelación inmediata y termina."));
    parser.addOption(triggerOnce);
    parser.process(app);

    WakeMonitor monitor;
    if (parser.isSet(triggerOnce)) {
        monitor.triggerReveal(QStringLiteral("manual-cli"), true);
        return 0;
    }

    monitor.start();
    return app.exec();
}
