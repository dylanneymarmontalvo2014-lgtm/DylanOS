#include "RevealPlugin.h"
#include "RevealBridge.h"

#include <QQmlEngine>

static QObject *revealBridgeProvider(QQmlEngine *, QJSEngine *)
{
    return new RevealBridge();
}

void RevealPlugin::registerTypes(const char *uri)
{
    qmlRegisterSingletonType<RevealBridge>(uri, 1, 0, "RevealBridge", revealBridgeProvider);
}
