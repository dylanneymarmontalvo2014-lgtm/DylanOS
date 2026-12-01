#include "WallpaperResolver.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTextStream>
#include <QUrl>

namespace DylanOS {

namespace {

bool isLockWallpaper(const QString &path)
{
    return path.contains(QStringLiteral("dylanos-lock"), Qt::CaseInsensitive);
}

QString resolveImageOrBundle(const QString &rawPath)
{
    QString path = rawPath.trimmed();
    if (path.isEmpty()) {
        return QString();
    }
    if (path.startsWith(QStringLiteral("file://"))) {
        path = QUrl(path).toLocalFile();
    }
    if (isLockWallpaper(path)) {
        return QString();
    }

    QFileInfo info(path);
    if (info.isFile()) {
        return info.absoluteFilePath();
    }
    if (info.isDir()) {
        const QDir imagesDir(path + QStringLiteral("/contents/images"));
        if (imagesDir.exists()) {
            const QStringList preferred = {
                QStringLiteral("1920x1080.png"),
                QStringLiteral("1920x1080.jpg"),
                QStringLiteral("2560x1440.png"),
                QStringLiteral("2560x1440.jpg"),
                QStringLiteral("3840x2160.png"),
                QStringLiteral("1280x720.png")
            };
            for (const QString &name : preferred) {
                const QString candidate = imagesDir.filePath(name);
                if (QFileInfo::exists(candidate) && !isLockWallpaper(candidate)) {
                    return candidate;
                }
            }
            const QStringList anyImage = imagesDir.entryList(
                {QStringLiteral("*.png"), QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"), QStringLiteral("*.webp")},
                QDir::Files,
                QDir::Name);
            for (const QString &name : anyImage) {
                const QString candidate = imagesDir.filePath(name);
                if (!isLockWallpaper(candidate)) {
                    return candidate;
                }
            }
        }
    }
    return QString();
}

} // namespace

QString resolveDesktopWallpaperPath(const QString &appletsrcPath, const QString &fallbackPath)
{
    QFile file(appletsrcPath);
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QTextStream in(&file);
        bool inWallpaperGeneral = false;
        while (!in.atEnd()) {
            const QString line = in.readLine().trimmed();
            if (line.startsWith(QLatin1Char('['))) {
                inWallpaperGeneral = line.contains(QStringLiteral("[Wallpaper]"))
                    && line.endsWith(QStringLiteral("[General]"));
                continue;
            }
            if (!inWallpaperGeneral) {
                continue;
            }
            if (line.startsWith(QStringLiteral("Image="))) {
                const QString resolved = resolveImageOrBundle(line.mid(6));
                if (!resolved.isEmpty()) {
                    return resolved;
                }
            }
        }
    }

    const QString resolvedFallback = resolveImageOrBundle(fallbackPath);
    if (!resolvedFallback.isEmpty()) {
        return resolvedFallback;
    }
    const QString secondary = QStringLiteral("/usr/share/wallpapers/DylanOS/DylanOS-Dark.png");
    return QFileInfo::exists(secondary) ? secondary : QString();
}

bool syncDesktopWallpaperState(const QString &configDir,
                               const QString &stateDir,
                               const QString &fallbackPath)
{
    const QString appletsrc = QDir(configDir).filePath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"));
    const QString wallpaper = resolveDesktopWallpaperPath(appletsrc, fallbackPath);
    if (wallpaper.isEmpty()) {
        return false;
    }

    const QDir targetDir(QDir(stateDir).filePath(QStringLiteral("dylanos")));
    if (!targetDir.exists() && !QDir().mkpath(targetDir.absolutePath())) {
        return false;
    }

    const QString linkPath = targetDir.filePath(QStringLiteral("desktop-wallpaper"));
    const QString tmpLink = targetDir.filePath(QStringLiteral(".desktop-wallpaper.tmp"));
    QFile::remove(tmpLink);
    if (!QFile::link(wallpaper, tmpLink)) {
        return false;
    }
    QFile::remove(linkPath);
    if (!QFile::rename(tmpLink, linkPath)) {
        QFile::remove(tmpLink);
        return false;
    }
    return true;
}

} // namespace DylanOS
