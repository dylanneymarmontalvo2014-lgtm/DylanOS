"""Color de énfasis del sistema para las apps PySide6 de DylanOS.

Equivale a scripts/theme-tokens/dylanosaccent.h: lee `kdeglobals [General]
AccentColor` (`#RRGGBB` de DylanOS Configuration o `r,g,b` de KDE), usa el
crimson de fábrica si falta y vigila el archivo y su carpeta para seguir los
cambios sin reiniciar. `DYLANOS_ACCENT=#RRGGBB` fuerza un color para QA.
Se publica en QML como la propiedad de contexto `dylanosAccent`, que lee el
singleton ThemeTokens. Copia canónica: scripts/theme-tokens/dylanos_accent.py.
"""

from __future__ import annotations

import os
from pathlib import Path

from PySide6.QtCore import Property, QFileSystemWatcher, QObject, QStandardPaths, QTimer, Signal
from PySide6.QtGui import QColor

FALLBACK = "#DC143C"


def config_file() -> Path:
    base = QStandardPaths.writableLocation(QStandardPaths.StandardLocation.GenericConfigLocation)
    return Path(base) / "kdeglobals"


def parse(raw: str | None) -> QColor:
    value = (raw or "").strip()
    if value.startswith("#"):
        if len(value) == 7:
            try:
                rgb = int(value[1:], 16)
            except ValueError:
                return QColor()
            return QColor((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255)
        return QColor()
    parts = value.split(",")
    if len(parts) != 3:
        return QColor()
    try:
        channels = [int(p.strip()) for p in parts]
    except ValueError:
        return QColor()
    if any(c < 0 or c > 255 for c in channels):
        return QColor()
    return QColor(*channels)


def read_file(path: Path) -> QColor:
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return QColor()
    group = ""
    for raw in lines:
        line = raw.strip()
        if line.startswith("[") and line.endswith("]"):
            group = line[1:-1]
        elif group == "General" and "=" in line:
            key, value = line.split("=", 1)
            if key.strip() == "AccentColor":
                return parse(value)
    return QColor()


def current() -> QColor:
    forced = parse(os.environ.get("DYLANOS_ACCENT"))
    if forced.isValid():
        return forced
    stored = read_file(config_file())
    return stored if stored.isValid() else QColor(FALLBACK)


class DylanosAccent(QObject):
    colorChanged = Signal()

    def __init__(self, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._color = current()
        self._watcher = QFileSystemWatcher(self)
        self._debounce = QTimer(self)
        self._debounce.setSingleShot(True)
        self._debounce.setInterval(120)
        self._debounce.timeout.connect(self._reload)
        self._watcher.fileChanged.connect(lambda _p: self._debounce.start())
        self._watcher.directoryChanged.connect(lambda _p: self._debounce.start())
        if not os.environ.get("DYLANOS_ACCENT"):
            folder = config_file().parent
            if folder.is_dir():
                self._watcher.addPath(str(folder))
            self._rewatch_file()

    def _rewatch_file(self) -> None:
        path = str(config_file())
        if os.path.exists(path) and path not in self._watcher.files():
            self._watcher.addPath(path)

    def _reload(self) -> None:
        self._rewatch_file()
        nxt = current()
        if nxt == self._color:
            return
        self._color = nxt
        self.colorChanged.emit()

    def _get_color(self) -> QColor:
        return self._color

    color = Property(QColor, _get_color, notify=colorChanged)


def install(engine) -> DylanosAccent:
    """Publica el acento antes de cargar QML; el objeto vive con el motor."""
    accent = DylanosAccent(engine)
    engine.rootContext().setContextProperty("dylanosAccent", accent)
    return accent
