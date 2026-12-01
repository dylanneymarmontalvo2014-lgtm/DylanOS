#pragma once

#include <QString>

namespace DylanOS {

QString resolveDesktopWallpaperPath(const QString &appletsrcPath,
                                    const QString &fallbackPath = QStringLiteral("/usr/share/wallpapers/DylanOS/dylanos-default.png"));

bool syncDesktopWallpaperState(const QString &configDir,
                               const QString &stateDir,
                               const QString &fallbackPath = QStringLiteral("/usr/share/wallpapers/DylanOS/dylanos-default.png"));

} // namespace DylanOS
