#include "RevealBridge.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusServiceWatcher>

RevealBridge::RevealBridge(QObject *parent)
    : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        if (auto *iface = bus.interface()) {
            m_splashActive = iface->isServiceRegistered(QStringLiteral("org.kde.KSplash"));
        }

        m_splashWatcher = new QDBusServiceWatcher(
            QStringLiteral("org.kde.KSplash"),
            bus,
            QDBusServiceWatcher::WatchForUnregistration,
            this);
        connect(m_splashWatcher, &QDBusServiceWatcher::serviceUnregistered,
                this, &RevealBridge::onSplashUnregistered);

        bus.connect(
            QString(),
            QStringLiteral("/Reveal"),
            QStringLiteral("org.dylanos.SessionReveal"),
            QStringLiteral("revealWidgets"),
            this,
            SLOT(onRevealWidgetsSignal(int)));

        bus.connect(
            QStringLiteral("org.freedesktop.ScreenSaver"),
            QStringLiteral("/ScreenSaver"),
            QStringLiteral("org.freedesktop.ScreenSaver"),
            QStringLiteral("ActiveChanged"),
            this,
            SLOT(onScreenSaverActiveChanged(bool)));
    }
    m_cooldown.start();
}

bool RevealBridge::splashActive() const
{
    return m_splashActive;
}

void RevealBridge::onRevealWidgetsSignal(int delayMs)
{
    emitDebounced(delayMs);
}

void RevealBridge::onSplashUnregistered(const QString &)
{
    m_splashActive = false;
    // Justo después de la aparición del fondo (0 ms) y los paneles (120 ms).
    emitDebounced(210);
}

void RevealBridge::onScreenSaverActiveChanged(bool active)
{
    if (!active) {
        emitDebounced(210);
    }
}

void RevealBridge::emitDebounced(int delayMs)
{
    if (m_hasEmitted && m_cooldown.elapsed() < 700) {
        return;
    }
    m_hasEmitted = true;
    m_cooldown.restart();
    emit revealRequested(qMax(0, delayMs));
}
