#ifndef SYSTEMSERVICE_H
#define SYSTEMSERVICE_H

#include <QFileSystemWatcher>
#include <QObject>
#include <QProcess>
#include <QVariantList>
#include <QVariantMap>

// Puente entre la interfaz QML de DylanOS Configuration y el sistema real:
// utilidades de KDE Plasma (plasma-apply-*, kcmshell), NetworkManager,
// PulseAudio (pactl), bluetoothctl, powerprofilesctl, timedatectl y datos
// de hardware leídos de /proc y /sys.
class SystemService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool dark READ dark NOTIFY darkChanged)
    Q_PROPERTY(QString accent READ accent WRITE setAccent NOTIFY accentChanged)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(QString releaseChannel READ releaseChannel CONSTANT)
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY brightnessChanged)
    Q_PROPERTY(int maxBrightness READ maxBrightness CONSTANT)
    Q_PROPERTY(bool brightnessAvailable READ brightnessAvailable CONSTANT)

public:
    explicit SystemService(QObject *parent = nullptr);

    bool dark() const;
    QString accent() const;
    void setAccent(const QString &hex);
    int brightness() const;
    void setBrightness(int value);
    int maxBrightness() const;
    bool brightnessAvailable() const;

    Q_INVOKABLE bool has(const QString &program) const;
    Q_INVOKABLE QString exec(const QString &program, const QStringList &args, int timeoutMs = 10000) const;
    Q_INVOKABLE QString lastError() const { return m_lastError; }
    Q_INVOKABLE void launchDetached(const QString &program, const QStringList &args);
    // Ejecución sin bloquear la UI: el resultado llega por taskDone(tag, ok, salida).
    Q_INVOKABLE void execAsync(const QString &tag, const QString &program, const QStringList &args);
    Q_INVOKABLE bool fileExists(const QString &path) const;
    // Fecha de modificación (ms desde epoch, 0 si no existe) para mostrar «última vez».
    Q_INVOKABLE double fileModified(const QString &path) const;
    Q_INVOKABLE QString homePath() const;
    Q_INVOKABLE QString env(const QString &name) const;

    // Módulos KCM nativos (arquitectura de KDE System Settings).
    Q_INVOKABLE void openKcm(const QVariantList &candidates);

    // Información del sistema (página Sistema / Acerca de).
    Q_INVOKABLE QVariantMap sysInfo() const;

    // Versión del sistema y canal de lanzamiento (página Sistema / Acerca de).
    QString version() const;
    QString releaseChannel() const;

    // Apariencia: esquemas de color, acento, fondos.
    Q_INVOKABLE QVariantList colorSchemes();
    Q_INVOKABLE bool applyColorScheme(const QString &name);
    Q_INVOKABLE QVariantList wallpapers();
    Q_INVOKABLE bool applyWallpaper(const QString &pathOrUrl);
    Q_INVOKABLE QString currentWallpaper() const;
    Q_INVOKABLE void applyCursor(const QString &theme);

    // Tema de iconos (kdeglobals [Icons] Theme).
    Q_INVOKABLE QVariantList iconThemes();
    Q_INVOKABLE bool applyIconTheme(const QString &name);
    QString iconThemeName() const;
    Q_PROPERTY(QString iconThemeName READ iconThemeName NOTIFY iconThemeChanged)

    // Acabado Crimson-glass: marco translúcido + desenfoque del compositor.
    Q_INVOKABLE bool glassEnabled();
    Q_INVOKABLE bool setGlassEnabled(bool enabled);

    // Sonido real vía pactl.
    Q_INVOKABLE QVariantMap audio() const;        // valor cacheado
    Q_INVOKABLE void refreshAudio();              // recarga asíncrona
    Q_INVOKABLE bool setSinkVolume(int percent);
    Q_INVOKABLE bool setMicVolume(int percent);
    Q_INVOKABLE bool setSinkMute(bool mute);
    Q_INVOKABLE bool setMicMute(bool mute);
    Q_INVOKABLE bool setDefaultSink(const QString &name);
    Q_INVOKABLE bool setDefaultSource(const QString &name);
    Q_INVOKABLE void playTestSound();

    // Red real vía nmcli.
    Q_INVOKABLE QVariantMap network() const;      // valor cacheado
    Q_INVOKABLE void refreshNetwork();            // recarga asíncrona
    Q_INVOKABLE bool setWifi(bool enabled);
    Q_INVOKABLE void connectWifi(const QString &ssid, const QString &password);
    Q_INVOKABLE void wifiRescan();
    Q_INVOKABLE void forgetWifi(const QString &ssid);

    // Bluetooth real vía bluetoothctl.
    Q_INVOKABLE QVariantMap bluetooth() const;    // valor cacheado
    Q_INVOKABLE void refreshBluetooth();          // recarga asíncrona
    Q_INVOKABLE bool setBluetooth(bool enabled);
    Q_INVOKABLE void btConnect(const QString &mac);
    Q_INVOKABLE void btDisconnect(const QString &mac);
    Q_INVOKABLE bool btRemove(const QString &mac);
    Q_INVOKABLE void btScan();
    Q_INVOKABLE void btPair(const QString &mac);

    // Energía real vía powerprofilesctl + batería en /sys.
    Q_INVOKABLE QVariantMap power();
    Q_INVOKABLE bool setPowerProfile(const QString &profile);
    // powerdevil relee powerdevilrc (suspensión, pantalla, tapa, botón).
    Q_INVOKABLE void reloadPowerManagement();

    // KWin: relectura de kwinrc y carga/descarga de efectos (lupa, luz nocturna).
    Q_INVOKABLE void reconfigureKWin();
    Q_INVOKABLE bool setKWinEffect(const QString &effect, bool enabled);
    // kaccess relee kaccessrc (teclas especiales, lector de pantalla).
    Q_INVOKABLE void reloadAccessibility();

    // Almacenamiento real.
    Q_INVOKABLE QVariantMap storage() const;
    Q_INVOKABLE QVariantList volumes() const;
    Q_INVOKABLE bool emptyTrash();

    // Privacidad: cámaras y procesos que las usan, historial de actividad.
    Q_INVOKABLE QVariantMap cameraInfo() const;
    Q_INVOKABLE bool clearRecentHistory();
    // Bloqueo de pantalla: el servicio de bloqueo relee kscreenlockerrc.
    Q_INVOKABLE void reloadScreenLocker();
    Q_INVOKABLE void lockScreen();

    // Aplicaciones instaladas y predeterminadas reales (lazy-loaded).
    Q_INVOKABLE QVariantList installedApps() const;
    Q_INVOKABLE QString defaultApp(const QString &kind) const;
    Q_INVOKABLE QVariantList defaultAppCandidates(const QString &kind) const;
    Q_INVOKABLE bool setDefaultApp(const QString &kind, const QString &desktopFile);

    // Fecha/hora e idioma.
    Q_INVOKABLE QVariantMap dateTime();
    Q_INVOKABLE void setNtp(bool enabled);
    Q_INVOKABLE void setTimezone(const QString &tz);
    Q_INVOKABLE QStringList timezones();

    // Cuenta de usuario real.
    Q_INVOKABLE QVariantMap userInfo() const;

    // Preferencias del escritorio aplicables sin KCM.
    Q_INVOKABLE bool setSingleClick(bool single);
    Q_INVOKABLE bool singleClick() const;
    Q_INVOKABLE bool setRestoreSession(bool enabled);
    Q_INVOKABLE bool restoreSession() const;

    // Actualizaciones automáticas reales (unattended-upgrades, vía polkit).
    Q_INVOKABLE QVariantMap autoUpdates() const;
    Q_INVOKABLE bool setAutoUpdates(bool enabled);

    Q_INVOKABLE bool configBool(const QString &file, const QString &group, const QString &key) const;
    Q_INVOKABLE QString configString(const QString &file, const QString &group, const QString &key) const;
    Q_INVOKABLE bool writeConfig(const QString &file, const QString &group, const QString &key, const QString &value);
    Q_INVOKABLE bool deleteConfig(const QString &file, const QString &group, const QString &key);

signals:
    void darkChanged();
    void accentChanged();
    void iconThemeChanged();
    void brightnessChanged();
    void actionFailed(const QString &message);
    void taskDone(const QString &tag, bool ok, const QString &output);
    void audioChanged();
    void networkChanged();
    void bluetoothChanged();

private slots:
    void reloadTheme();

private:
    QString kcmShell() const;
    // Prueba en segundo plano el siguiente candidato KCM sin bloquear la UI.
    void probeNextKcm();
    QString configPath(const QString &file) const;
    QString currentSchemeFile() const;
    bool writeKey(const QString &file, const QString &group, const QString &key, const QString &value,
                  bool remove = false);
    QString readKey(const QString &file, const QString &group, const QString &key) const;
    bool isDarkSchemeFile(const QString &path) const;
    QString resolveWallpaperImage(const QString &dir) const;
    static QStringList splitNmcliFields(const QString &line);

    // Helpers asíncronos para operaciones que bloquean
    void runAsync(const QString &program, const QStringList &args, const QString &tag);
    void onProcessFinished(QProcess *process, const QString &tag, int code, QProcess::ExitStatus status);

    QVariantMap m_audioCache;
    QVariantMap m_networkCache;
    QVariantMap m_bluetoothCache;
    QStringList m_timezones;

    QFileSystemWatcher m_watcher;
    mutable QString m_lastError;
    QString m_iconTheme;
    QStringList m_kcmCandidates;
    int m_kcmIndex = 0;
    int m_kcmGeneration = 0;
};

#endif
