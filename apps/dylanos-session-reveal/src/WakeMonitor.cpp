#include "WakeMonitor.h"
#include "WallpaperResolver.h"

#include <KIdleTime>

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QGuiApplication>
#include <QLibrary>
#include <QScreen>
#include <QStandardPaths>
#include <QTimer>

namespace {
constexpr int kIdleThresholdMs = 4000;
constexpr int kDpmsIdlePollMs = 2000;
constexpr qint64 kRevealCooldownMs = 900;
constexpr int kWidgetRevealDelayMs = 210;
constexpr unsigned short kDpmsModeOn = 0;
} // namespace

WakeMonitor::WakeMonitor(QObject *parent)
    : QObject(parent)
    , m_dpmsPollTimer(new QTimer(this))
    , m_configWatcher(new QFileSystemWatcher(this))
{
    m_dpmsPollTimer->setInterval(kDpmsIdlePollMs);
    connect(m_dpmsPollTimer, &QTimer::timeout, this, &WakeMonitor::onDpmsIdlePoll);
    connect(m_configWatcher, &QFileSystemWatcher::fileChanged,
            this, &WakeMonitor::onAppletsrcChanged);
    connect(m_configWatcher, &QFileSystemWatcher::directoryChanged,
            this, &WakeMonitor::onAppletsrcChanged);
    m_cooldown.start();
}

WakeMonitor::~WakeMonitor()
{
    if (m_xDisplay && m_xCloseDisplay) {
        m_xCloseDisplay(m_xDisplay);
        m_xDisplay = nullptr;
    }
    delete m_xextLib;
    delete m_x11Lib;
}

void WakeMonitor::start()
{
    syncWallpaper();

    const QString configDir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QString appletsrc = QDir(configDir).filePath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"));
    if (QFileInfo::exists(appletsrc)) {
        m_configWatcher->addPath(appletsrc);
    } else if (!configDir.isEmpty()) {
        m_configWatcher->addPath(configDir);
    }

    auto sysBus = QDBusConnection::systemBus();
    if (sysBus.isConnected()) {
        sysBus.connect(
            QStringLiteral("org.freedesktop.login1"),
            QStringLiteral("/org/freedesktop/login1"),
            QStringLiteral("org.freedesktop.login1.Manager"),
            QStringLiteral("PrepareForSleep"),
            this,
            SLOT(onPrepareForSleep(bool)));

        sysBus.connect(
            QStringLiteral("org.freedesktop.UPower"),
            QStringLiteral("/org/freedesktop/UPower"),
            QStringLiteral("org.freedesktop.DBus.Properties"),
            QStringLiteral("PropertiesChanged"),
            this,
            SLOT(onUPowerPropertiesChanged(QString, QVariantMap, QStringList)));

        QDBusInterface upowerProps(
            QStringLiteral("org.freedesktop.UPower"),
            QStringLiteral("/org/freedesktop/UPower"),
            QStringLiteral("org.freedesktop.DBus.Properties"),
            sysBus);
        if (upowerProps.isValid()) {
            QDBusReply<QVariant> reply = upowerProps.call(
                QStringLiteral("Get"),
                QStringLiteral("org.freedesktop.UPower"),
                QStringLiteral("LidIsClosed"));
            if (reply.isValid()) {
                m_lidWasClosed = reply.value().toBool();
            }
        }
    }

    auto sesBus = QDBusConnection::sessionBus();
    if (sesBus.isConnected()) {
        sesBus.connect(
            QStringLiteral("org.kde.Solid.PowerManagement"),
            QStringLiteral("/org/kde/Solid/PowerManagement"),
            QStringLiteral("org.kde.Solid.PowerManagement"),
            QStringLiteral("lidClosedChanged"),
            this,
            SLOT(onSolidLidClosedChanged(bool)));

        sesBus.connect(
            QStringLiteral("org.freedesktop.ScreenSaver"),
            QStringLiteral("/ScreenSaver"),
            QStringLiteral("org.freedesktop.ScreenSaver"),
            QStringLiteral("ActiveChanged"),
            this,
            SLOT(onScreenSaverActiveChanged(bool)));
    }

    if (auto *guiApp = qobject_cast<QGuiApplication *>(QCoreApplication::instance())) {
        connect(guiApp, &QGuiApplication::screenAdded, this, &WakeMonitor::onScreenAdded);
        connect(guiApp, &QGuiApplication::screenRemoved, this, &WakeMonitor::onScreenRemoved);
        initX11Dpms();
    }

    auto *idle = KIdleTime::instance();
    connect(idle, &KIdleTime::timeoutReached, this, &WakeMonitor::onIdleTimeoutReached);
    connect(idle, &KIdleTime::resumingFromIdle, this, &WakeMonitor::onResumingFromIdle);
    m_idleTimeoutId = idle->addIdleTimeout(kIdleThresholdMs);
}

void WakeMonitor::initX11Dpms()
{
    if (QGuiApplication::platformName() != QStringLiteral("xcb")) {
        return;
    }
    m_x11Lib = new QLibrary(QStringLiteral("X11"), 6);
    m_xextLib = new QLibrary(QStringLiteral("Xext"), 6);
    if (!m_x11Lib->load() || !m_xextLib->load()) {
        return;
    }
    auto xOpenDisplay = reinterpret_cast<XOpenDisplayFn>(m_x11Lib->resolve("XOpenDisplay"));
    m_xCloseDisplay = reinterpret_cast<XCloseDisplayFn>(m_x11Lib->resolve("XCloseDisplay"));
    m_dpmsCapable = reinterpret_cast<DPMSCapableFn>(m_xextLib->resolve("DPMSCapable"));
    m_dpmsInfo = reinterpret_cast<DPMSInfoFn>(m_xextLib->resolve("DPMSInfo"));
    if (xOpenDisplay && m_xCloseDisplay && m_dpmsCapable && m_dpmsInfo) {
        m_xDisplay = xOpenDisplay(nullptr);
    }
}

bool WakeMonitor::queryX11DpmsOff(bool *isOff) const
{
    if (!m_xDisplay || !m_dpmsCapable || !m_dpmsInfo) {
        return false;
    }
    if (!m_dpmsCapable(m_xDisplay)) {
        return false;
    }
    unsigned short powerLevel = 0;
    unsigned char enabled = 0;
    if (!m_dpmsInfo(m_xDisplay, &powerLevel, &enabled)) {
        return false;
    }
    *isOff = (enabled != 0) && (powerLevel != kDpmsModeOn);
    return true;
}

bool WakeMonitor::isScreenLocked() const
{
    auto sesBus = QDBusConnection::sessionBus();
    if (!sesBus.isConnected()) {
        return false;
    }
    QDBusInterface saver(
        QStringLiteral("org.freedesktop.ScreenSaver"),
        QStringLiteral("/ScreenSaver"),
        QStringLiteral("org.freedesktop.ScreenSaver"),
        sesBus);
    if (!saver.isValid()) {
        return false;
    }
    QDBusReply<bool> active = saver.call(QStringLiteral("GetActive"));
    return active.isValid() && active.value();
}

void WakeMonitor::onPrepareForSleep(bool goingToSleep)
{
    if (!goingToSleep) {
        triggerReveal(QStringLiteral("resume-from-sleep"));
    }
}

void WakeMonitor::onUPowerPropertiesChanged(const QString &interfaceName,
                                            const QVariantMap &changed,
                                            const QStringList &)
{
    if (interfaceName != QStringLiteral("org.freedesktop.UPower")) {
        return;
    }
    const auto it = changed.constFind(QStringLiteral("LidIsClosed"));
    if (it == changed.constEnd()) {
        return;
    }
    const bool closed = it.value().toBool();
    const bool opened = m_lidWasClosed && !closed;
    m_lidWasClosed = closed;
    if (opened) {
        triggerReveal(QStringLiteral("upower-lid-opened"));
    }
}

void WakeMonitor::onSolidLidClosedChanged(bool closed)
{
    const bool opened = m_lidWasClosed && !closed;
    m_lidWasClosed = closed;
    if (opened) {
        triggerReveal(QStringLiteral("powerdevil-lid-opened"));
    }
}

void WakeMonitor::onScreenSaverActiveChanged(bool active)
{
    if (!active) {
        m_pendingUnlockReveal = false;
        triggerReveal(QStringLiteral("screen-unlocked"), true);
    }
}

void WakeMonitor::onScreenAdded(QScreen *)
{
    if (m_screensDropped || m_dpmsWasOff) {
        m_screensDropped = false;
        m_dpmsWasOff = false;
        triggerReveal(QStringLiteral("screen-added"));
    }
}

void WakeMonitor::onScreenRemoved(QScreen *)
{
    if (QGuiApplication::screens().size() <= 1) {
        m_screensDropped = true;
    }
}

void WakeMonitor::onIdleTimeoutReached(int id, int)
{
    if (id != m_idleTimeoutId) {
        return;
    }
    m_isIdle = true;
    bool off = false;
    if (queryX11DpmsOff(&off) && off) {
        m_dpmsWasOff = true;
    }
    m_dpmsPollTimer->start();
    KIdleTime::instance()->catchNextResumeEvent();
}

void WakeMonitor::onDpmsIdlePoll()
{
    if (!m_isIdle) {
        m_dpmsPollTimer->stop();
        return;
    }
    bool off = false;
    if (!queryX11DpmsOff(&off)) {
        return;
    }
    if (off) {
        m_dpmsWasOff = true;
    } else if (m_dpmsWasOff) {
        m_dpmsWasOff = false;
        m_isIdle = false;
        m_dpmsPollTimer->stop();
        triggerReveal(QStringLiteral("dpms-power-on"));
    }
}

void WakeMonitor::onResumingFromIdle()
{
    m_isIdle = false;
    m_dpmsPollTimer->stop();

    bool off = false;
    const bool knownOff = m_dpmsWasOff || (queryX11DpmsOff(&off) && off);
    m_dpmsWasOff = false;
    if (knownOff) {
        triggerReveal(QStringLiteral("dpms-resuming-from-idle"));
    }
}

void WakeMonitor::onAppletsrcChanged(const QString &)
{
    const QString configDir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QString appletsrc = QDir(configDir).filePath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"));
    if (QFileInfo::exists(appletsrc) && !m_configWatcher->files().contains(appletsrc)) {
        m_configWatcher->addPath(appletsrc);
    }
    syncWallpaper();
}

void WakeMonitor::syncWallpaper()
{
    const QString configDir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QString stateDir = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
    if (!configDir.isEmpty() && !stateDir.isEmpty()) {
        DylanOS::syncDesktopWallpaperState(configDir, stateDir);
    }
}

bool WakeMonitor::triggerReveal(const QString &reason, bool bypassLockCheck)
{
    if (!bypassLockCheck && isScreenLocked()) {
        m_pendingUnlockReveal = true;
        return false;
    }
    if (m_hasTriggered && m_cooldown.elapsed() < kRevealCooldownMs) {
        return false;
    }
    m_hasTriggered = true;
    m_cooldown.restart();

    dispatchRevealToCompositorAndWidgets();
    emit revealTriggered(reason);
    return true;
}

void WakeMonitor::dispatchRevealToCompositorAndWidgets()
{
    auto sesBus = QDBusConnection::sessionBus();
    if (!sesBus.isConnected()) {
        return;
    }

    QDBusInterface effects(
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("/Effects"),
        QStringLiteral("org.kde.kwin.Effects"),
        sesBus);
    if (effects.isValid()) {
        const QStringList active = effects.property("activeEffects").toStringList();
        const QString effectId = QStringLiteral("dylanos-desktop-reveal");
        if (!active.isEmpty() && !active.contains(effectId)) {
            effects.asyncCall(QStringLiteral("loadEffect"), effectId);
        } else {
            effects.asyncCall(QStringLiteral("reconfigureEffect"), effectId);
        }
    }

    QDBusMessage msg = QDBusMessage::createSignal(
        QStringLiteral("/Reveal"),
        QStringLiteral("org.dylanos.SessionReveal"),
        QStringLiteral("revealWidgets"));
    msg << kWidgetRevealDelayMs;
    sesBus.send(msg);
}
