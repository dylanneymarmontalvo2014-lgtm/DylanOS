#include <QtTest>
#include <QSignalSpy>

#include "WakeMonitor.h"
#include "WallpaperResolver.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>

class SessionRevealTest : public QObject
{
    Q_OBJECT

private slots:
    void testResolvesCustomDesktopWallpaperAndIgnoresLockWallpaper()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());

        const QString wp = tmp.filePath(QStringLiteral("custom-desktop.png"));
        QFile wpFile(wp);
        QVERIFY(wpFile.open(QIODevice::WriteOnly));
        wpFile.write("png");
        wpFile.close();

        const QString lockWp = tmp.filePath(QStringLiteral("dylanos-lock.png"));
        QFile lockFile(lockWp);
        QVERIFY(lockFile.open(QIODevice::WriteOnly));
        lockFile.write("png");
        lockFile.close();

        const QString appletsrc = tmp.filePath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"));
        QFile cfg(appletsrc);
        QVERIFY(cfg.open(QIODevice::WriteOnly | QIODevice::Text));
        cfg.write("[Containments][1][Wallpaper][org.kde.image][General]\n");
        cfg.write("Image=file://");
        cfg.write(wp.toUtf8());
        cfg.write("\n");
        cfg.close();

        QCOMPARE(DylanOS::resolveDesktopWallpaperPath(appletsrc, lockWp), wp);

        // Si el wallpaper configurado fuera dylanos-lock, debe rechazarse y caer al fallback.
        QVERIFY(cfg.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate));
        cfg.write("[Containments][1][Wallpaper][org.kde.image][General]\n");
        cfg.write("Image=file://");
        cfg.write(lockWp.toUtf8());
        cfg.write("\n");
        cfg.close();

        QCOMPARE(DylanOS::resolveDesktopWallpaperPath(appletsrc, wp), wp);
    }

    void testSyncDesktopWallpaperCreatesSymlinkInStateDir()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString configDir = tmp.filePath(QStringLiteral("config"));
        const QString stateDir = tmp.filePath(QStringLiteral("state"));
        QVERIFY(QDir().mkpath(configDir));

        const QString wp = tmp.filePath(QStringLiteral("escritorio.png"));
        QFile wpFile(wp);
        QVERIFY(wpFile.open(QIODevice::WriteOnly));
        wpFile.write("png");
        wpFile.close();

        const QString appletsrc = QDir(configDir).filePath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"));
        QFile cfg(appletsrc);
        QVERIFY(cfg.open(QIODevice::WriteOnly | QIODevice::Text));
        cfg.write("[Containments][2][Wallpaper][org.kde.image][General]\nImage=");
        cfg.write(wp.toUtf8());
        cfg.write("\n");
        cfg.close();

        QVERIFY(DylanOS::syncDesktopWallpaperState(configDir, stateDir));
        const QString linkPath = QDir(stateDir).filePath(QStringLiteral("dylanos/desktop-wallpaper"));
        QFileInfo info(linkPath);
        QVERIFY(info.isSymLink());
        QCOMPARE(info.symLinkTarget(), QFileInfo(wp).absoluteFilePath());
    }

    void testWakeMonitorDebouncesRapidTriggers()
    {
        WakeMonitor monitor;
        QSignalSpy spy(&monitor, &WakeMonitor::revealTriggered);
        QVERIFY(monitor.triggerReveal(QStringLiteral("lid-opened"), true));
        QVERIFY(!monitor.triggerReveal(QStringLiteral("dpms-on"), true));
        QCOMPARE(spy.count(), 1);
    }
};

QTEST_MAIN(SessionRevealTest)
#include "tst_session_reveal.moc"
