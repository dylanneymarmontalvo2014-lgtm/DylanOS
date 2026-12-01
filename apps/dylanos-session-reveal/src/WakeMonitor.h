#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QStringList>
#include <QVariantMap>

class QFileSystemWatcher;
class QLibrary;
class QScreen;
class QTimer;

class WakeMonitor : public QObject
{
    Q_OBJECT

public:
    explicit WakeMonitor(QObject *parent = nullptr);
    ~WakeMonitor() override;

    void start();
    bool triggerReveal(const QString &reason, bool bypassLockCheck = false);

signals:
    void revealTriggered(const QString &reason);

private slots:
    void onPrepareForSleep(bool goingToSleep);
    void onUPowerPropertiesChanged(const QString &interfaceName,
                                   const QVariantMap &changed,
                                   const QStringList &invalidated);
    void onSolidLidClosedChanged(bool closed);
    void onScreenSaverActiveChanged(bool active);
    void onScreenAdded(QScreen *screen);
    void onScreenRemoved(QScreen *screen);
    void onIdleTimeoutReached(int id, int msec);
    void onResumingFromIdle();
    void onDpmsIdlePoll();
    void onAppletsrcChanged(const QString &path);

private:
    bool isScreenLocked() const;
    bool queryX11DpmsOff(bool *isOff) const;
    void initX11Dpms();
    void syncWallpaper();
    void dispatchRevealToCompositorAndWidgets();

    bool m_lidWasClosed = false;
    bool m_dpmsWasOff = false;
    bool m_pendingUnlockReveal = false;
    bool m_screensDropped = false;
    bool m_isIdle = false;
    bool m_hasTriggered = false;
    int m_idleTimeoutId = 0;

    QElapsedTimer m_cooldown;
    QTimer *m_dpmsPollTimer = nullptr;
    QFileSystemWatcher *m_configWatcher = nullptr;

    // Carga dinámica de libX11 / libXext para consultar DPMS en X11 sin
    // requerir paquetes -dev adicionales en tiempo de compilación.
    QLibrary *m_x11Lib = nullptr;
    QLibrary *m_xextLib = nullptr;
    void *m_xDisplay = nullptr;
    using XOpenDisplayFn = void *(*)(const char *);
    using XCloseDisplayFn = int (*)(void *);
    using DPMSCapableFn = int (*)(void *);
    using DPMSInfoFn = int (*)(void *, unsigned short *, unsigned char *);
    XCloseDisplayFn m_xCloseDisplay = nullptr;
    DPMSCapableFn m_dpmsCapable = nullptr;
    DPMSInfoFn m_dpmsInfo = nullptr;
};
