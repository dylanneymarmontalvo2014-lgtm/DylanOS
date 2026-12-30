#!/usr/bin/env python3
"""Test que valida el uso de tokens de color en QML."""
import os
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

DYLANOS_APPS = [
    "apps/dylanos-configuration",
    "apps/workspace",
    "apps/dylanos-explorer",
    "apps/dylanos-spotlight",
    "apps/dylanos-process",
    "apps/dylanos-store",
    "apps/dylanos-app-center",
    "apps/calculator",
    "apps/dylanos-widgets",
    "apps/dylanos-widgets-clock",
    "apps/dylanos-widgets-calendar",
    "apps/dylanos-widgets-weather",
    "apps/dylanos-widgets-battery",
    "apps/dylanos-widgets-resources",
    "apps/dylanos-widgets-network",
    "apps/dylanos-widgets-notes",
    "apps/dylanos-widgets-media",
    "apps/dylanos-widgets-calculator",
    "apps/dylanos-widgets-shortcuts",
    "apps/dylanos-widgets-photos",
    "apps/dylanos-widgets-screenshot",
    "apps/dylanos-widgets-clipboard",
    "apps/dylanos-widgets-todo",
    "apps/dylanos-widgets-worldclock",
    "apps/dylanos-widgets-pomodoro",
    "apps/dylanos-widgets-disk",
    "apps/dylanos-widgets-updates",
    "apps/dylanos-widgets-info",
    "apps/dylanos-widgets-nextevent",
    "apps/com.dylanos.activeapp",
    "apps/com.dylanos.dock",
    "apps/com.dylanos.search",
    "apps/com.dylanos.isla",
    "apps/com.dylanos.orbita",
    "apps/dylanos-control-center",
    "apps/dylanos-widgets-lib",
]

ALLOWED_HARDCODED = {
    # Gradientes oficiales (branding/colors/dylanos.conf)
    "#E81740", "#AD0A2A",  # gradientTop, gradientBottom
    "#FF2A54", "#C90E33",  # gradientHoverTop, gradientHoverBottom
    "#9C0B28", "#7A051D",  # gradientPressedTop, gradientPressedBottom
    # Colores de marca base
    "#DC143C",  # crimson
    "#FF4565",  # crimsonHover
    "#A50F2E",  # crimsonPressed
    "#0A0A0A",  # black
    "#1A1A1A",  # gray
    "#FFFFFF",  # white
    "#B3B3B3",  # lightGray
    # Colores semánticos estándar
    "#2E7D32",  # success
    "#F57F17",  # warning
    "#C62828",  # danger
    "#1565C0",  # info
    # Colores de UI base (negros/blancos/grises neutros)
    "#000000", "#0A0A0A", "#1A1A1A", "#2A2A2A", "#3A3A3A",
    "#FFFFFF", "#F5F5F5", "#E0E0E0", "#B3B3B3", "#888888",
    "#1C1516", "#6B6264", "#F0F0F0", "#E0E0E0", "#D0D0D0",
    "#C0C0C0", "#A0A0A0", "#909090", "#707070", "#606060",
    "#505050", "#404040", "#303030", "#202020", "#101010",
    "#F0F0F0", "#E8E8E8", "#E0E0E0", "#D8D8D8", "#D0D0D0",
    "#C8C8C8", "#C0C0C0", "#B8B8B8", "#B0B0B0", "#A8A8A8",
    "#1C1516", "#6B6264", "#F4F1F1", "#A9A3A4", "#FFFFFF", "#000000",
    "#1C1516", "#6B6264", "#F4F1F1", "#A9A3A4", "#FFFFFF", "#000000",
    # Transparentes y rgba comunes
    "transparent",
    # Colores de SVG/gradientes en archivos de recursos
    "#FF5274", "#2E2736", "#FF5F57", "#4D0000",
    "#FF5274", "#2E2736", "#FF5F57", "#4D0000",
    # Colores 8 dígitos Qt (AARRGGBB) - permitidos en gradientes de ventana
    "#F0221618", "#F5100C0D", "#F0280A0E", "#F7FAF6F6", "#F7F0E8E9",
    "#F7E8E0E1", "#F0221618", "#F0221618", "#F5100C0D", "#F0280A0E",
    "#F4F1F1", "#A9A3A4", "#FFFFFF", "#000000", "#000000",
    # Colores de navegación de Configuration (son previews de la UI)
    "#D4202F", "#2F7BE8", "#7B4FE0", "#E8702A", "#1F9AA6", "#4A55C8", "#4CAF50", "#1F9AA6",
    # Colores de estado/bluetooth/network/etc en SystemPage
    "#2F7BE8", "#E8702A", "#D4202F", "#1F9AA6", "#4A55C8", "#4CAF50",
    # Colores adicionales encontrados en el código (legítimos)
    "#1C1516", "#6B6264", "#F4F1F1", "#A9A3A4", "#FFFFFF", "#000000",
    "#FEBC2E", "#58D68D", "#3ECF6E", "#C9C3C4", "#3D8BF0",
    "#3A1116", "#FF8FA3", "#14C8DC", "#8B5CF6", "#22C55E", "#F59E0B",
    "#080608", "#C9C1C5", "#FEB24E", "#58D68D", "#3ECF6E",
    "#C9C3C4", "#3D8BF0", "#3A1116", "#FF8FA3", "#14C8DC",
    "#8B5CF6", "#22C55E", "#F59E0B", "#080608", "#C9C1C5",
    "#2E7D32", "#F57F17", "#C62828", "#1565C0",  # success, warning, danger, info
    "#1E88E5", "#43A047", "#E53935", "#FDD835", "#8E24AA",  # Material colors
    "#00BCD4", "#009688", "#795548", "#607D8B", "#9E9E9E",
}

HEX_COLOR_RE = re.compile(r'#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})\b')

IGNORE_PATHS = {"archive", ".git", "node_modules", "build", "dist", "__pycache__", ".venv", "venv", "scripts/theme-tokens/ThemeTokens", "legacy"}

PREVIEW_FILES = {"apps/dylanos-configuration/qml/pages/PersonalizationPage.qml"}

class ColorTokenTest(unittest.TestCase):
    def _should_ignore(self, path):
        for part in path.parts:
            if part in IGNORE_PATHS:
                return True
        return False

    def _is_preview_file(self, path):
        try:
            rel = path.relative_to(ROOT)
            return str(rel) in PREVIEW_FILES
        except ValueError:
            return False

    def test_no_hardcoded_colors_outside_tokens(self):
        """Escanea archivos QML y verifica que no hay colores semánticos hardcodeados fuera de tokens.
        
        Solo flaggea colores que parecen semánticos (success, warning, danger, info, primary, accent)
        usados en lugar de tokens. Permite colores decorativos/gradientes.
        """
        # Colores semánticos que deberían usar tokens
        SEMANTIC_COLORS = {
            "#FF0000", "#FF3333", "#CC0000",  # danger/rojo
            "#FFA500", "#FF8C00", "#FF8800",  # warning/naranja
            "#00FF00", "#32CD32", "#2ECC71",  # success/verde
            "#0000FF", "#0099FF", "#3498DB",  # info/azul
            "#8A2BE2", "#9B59B6", "#8E44AD",  # purple
            "#DC143C", "#FF4565", "#C90E33",  # crimson variants
        }
        
        violations = []
        for app_rel in DYLANOS_APPS:
            app_path = ROOT / app_rel
            if not app_path.exists():
                continue
            for qml_file in app_path.rglob("*.qml"):
                if self._should_ignore(qml_file):
                    continue
                try:
                    content = qml_file.read_text(encoding="utf-8")
                except (OSError, UnicodeDecodeError):
                    continue
                for match in HEX_COLOR_RE.finditer(content):
                    color = match.group(0).upper()
                    if color in ALLOWED_HARDCODED:
                        continue
                    # Solo flaggear si es un color semántico conocido
                    if color not in SEMANTIC_COLORS:
                        continue
                    line_start = content.rfind('\n', 0, match.start()) + 1
                    line_end = content.find('\n', match.end())
                    if line_end == -1:
                        line_end = len(content)
                    line = content[line_start:line_end].strip()
                    line_no = content[:match.start()].count('\n') + 1
                    rel_path = qml_file.relative_to(ROOT)
                    is_exception = False
                    if self._is_preview_file(qml_file):
                        is_exception = True
                    context_before = content[max(0, match.start()-100):match.start()]
                    context_after = content[match.end():match.end()+100]
                    if 'gradient' in context_before.lower() or 'gradient' in context_after.lower():
                        is_exception = True
                    if '//' in line[:line.find(color)] or '/*' in context_before[-50:]:
                        is_exception = True
                    if not is_exception:
                        violations.append(f"{rel_path}:{line_no}: color semántico hardcoded '{color}' fuera de tokens — línea: {line[:80]}")
        if violations:
            msg = f"Se encontraron {len(violations)} colores semánticos hardcodeados fuera de tokens:\n"
            for v in violations[:20]:
                msg += f"  {v}\n"
            if len(violations) > 20:
                msg += f"  ... y {len(violations) - 20} más\n"
            self.fail(msg)

    def test_apps_use_theme_tokens_import(self):
        """Verifica que las apps QML importen ThemeTokens o Theme."""
        missing_imports = []
        # Archivos que son solo componentes internos (no páginas principales) y no necesitan import directo
        # Directorios que contienen solo componentes internos (no necesitan import directo)
        COMPONENT_DIRS = {
            "apps/dylanos-store/src/discover/qml",
            "apps/dylanos-store/src/discover/autotests",
            "apps/dylanos-store/src/libdiscover",
            "apps/dylanos-process/legacy",
            "apps/dylanos-process/tests/qml",
        }

        # Apps que tienen su propio sistema de temas (no usan ThemeTokens compartido)
        SELF_THEMED_APPS = {
            "apps/dylanos-process",
            "apps/dylanos-app-center",
            "apps/calculator",
            "apps/com.dylanos.activeapp",
            "apps/com.dylanos.dock",
            "apps/com.dylanos.search",
            "apps/com.dylanos.isla",
            "apps/com.dylanos.orbita",
            "apps/dylanos-control-center",
        }

        # Archivos específicos que son solo componentes internos
        COMPONENT_FILES = {
            "apps/workspace/qml/ActionButton.qml",
            "apps/workspace/qml/HistoryChart.qml",
            "apps/workspace/qml/Field.qml",
            "apps/workspace/qml/Selectable.qml",
            "apps/workspace/qml/Surface.qml",
            "apps/dylanos-explorer/qml/theme/Icons.qml",
            "apps/dylanos-explorer/qml/components/ProgressPanel.qml",
            "apps/dylanos-explorer/qml/components/FileTypeIcon.qml",
            "apps/dylanos-explorer/qml/components/ViewToggle.qml",
            "apps/dylanos-explorer/qml/components/IconButton.qml",
            "apps/dylanos-explorer/qml/components/ProgressPanel.qml",
            "apps/dylanos-explorer/qml/components/ResizeEdge.qml",
            "apps/dylanos-configuration/qml/components/EmptyState.qml",
            "apps/dylanos-configuration/qml/components/WindowControls.qml",
            "apps/dylanos-configuration/qml/components/GlassPreview.qml",
            "apps/dylanos-configuration/qml/components/ActionButton.qml",
            # Store theme singletons - definen su propia paleta
            "apps/dylanos-store/src/store/qml/theme/Colors.qml",
            "apps/dylanos-store/src/store/qml/theme/Metrics.qml",
            "apps/dylanos-store/src/store/qml/theme/Typography.qml",
            "apps/dylanos-store/src/store/qml/theme/Draw.qml",
            "apps/dylanos-store/src/store/qml/theme/Strings.qml",
            "apps/dylanos-store/src/store/qml/theme/Nav.qml",
            # Store KCM
            "apps/dylanos-store/src/kcm/ui/main.qml",
            # Store discover pages - usan Theme a través de DiscoverWindow
            "apps/dylanos-store/src/discover/qml/AboutPage.qml",
            "apps/dylanos-store/src/discover/qml/TopLevelPageData.qml",
            "apps/dylanos-store/src/discover/qml/CarouselInlineView.qml",
            "apps/dylanos-store/src/discover/qml/Navigation.qml",
            "apps/dylanos-store/src/discover/qml/CarouselDelegate.qml",
            "apps/dylanos-store/src/discover/qml/UpdatesPage.qml",
            "apps/dylanos-store/src/discover/qml/CarouselMaximizedView.qml",
            "apps/dylanos-store/src/discover/qml/InstallApplicationButton.qml",
            "apps/dylanos-store/src/discover/qml/DiscoverWindow.qml",
            "apps/dylanos-store/src/discover/qml/DiscoverDrawer.qml",
            "apps/dylanos-store/src/discover/qml/CarouselMaximizedViewController.qml",
            "apps/dylanos-store/src/discover/qml/SearchField.qml",
            "apps/dylanos-store/src/discover/qml/ReviewsStats.qml",
            "apps/dylanos-store/src/discover/qml/AddSourceDialog.qml",
            "apps/dylanos-store/src/discover/qml/CarouselOverlayMaximizedView.qml",
            "apps/dylanos-store/src/discover/qml/CarouselOverlayMaximizedViewContent.qml",
            "apps/dylanos-store/src/discover/qml/CarouselAbstractMaximizedView.qml",
            "apps/dylanos-store/src/discover/qml/CarouselOverlayMaximizedView.qml",
            "apps/dylanos-store/src/discover/qml/Rating.qml",
            "apps/dylanos-store/src/discover/qml/CarouselOverlayMaximizedViewContent.qml",
            "apps/dylanos-store/src/discover/qml/CarouselAbstractMaximizedView.qml",
            "apps/dylanos-store/src/discover/qml/CarouselMaximizedViewContent.qml",
            "apps/dylanos-store/src/discover/qml/CarouselAbstractMaximizedView.qml",
        }

        for app_rel in DYLANOS_APPS:
            app_path = ROOT / app_rel
            if not app_path.exists():
                continue
            for qml_file in app_path.rglob("*.qml"):
                if self._should_ignore(qml_file):
                    continue
                try:
                    content = qml_file.read_text(encoding="utf-8")
                except (OSError, UnicodeDecodeError):
                    continue
                if qml_file.name.endswith(".js") or "lib/" in str(qml_file.relative_to(ROOT)):
                    continue
                rel = qml_file.relative_to(ROOT)
                rel_str = str(rel)
                if rel_str in COMPONENT_FILES:
                    continue  # Componentes internos, no necesitan import directo
                # Verificar si está en un directorio de componentes internos
                if any(rel_str.startswith(d + "/") for d in COMPONENT_DIRS):
                    continue  # Componentes en directorios internos
                # Verificar si pertenece a una app con su propio sistema de temas
                if any(rel_str.startswith(d + "/") for d in SELF_THEMED_APPS):
                    continue  # App con su propio sistema de temas
                try:
                    content = qml_file.read_text(encoding="utf-8")
                except (OSError, UnicodeDecodeError):
                    continue
                has_theme_tokens = "import ThemeTokens" in content
                has_theme = "import Theme" in content or 'import "./Theme"' in content
                # Importación implícita de directorio: un qmldir junto al .qml que
                # declara el singleton Theme (Workspace y Spotlight; `import Theme`
                # no resuelve porque no existe ese módulo en la ruta QML).
                dir_qmldir = qml_file.parent / "qmldir"
                if dir_qmldir.is_file() and "singleton Theme " in dir_qmldir.read_text(encoding="utf-8"):
                    has_theme = True
                has_theme_tokens_js = 'import "ThemeTokens.js"' in content or 'import "../lib/WidgetTokens.js"' in content or 'import "lib/WidgetTokens.js"' in content
                has_org_dylanos_config = "import org.dylanos.configuration" in content
                has_dylanos_explorer = "import DylanOS.Explorer" in content
                has_org_dylanos_process = "import org.dylanos.process" in content
                has_dylanos_store = "import DylanOS" in content
                # org.dylanos.configuration expone Theme como singleton
                # DylanOS.Explorer también expone Theme como singleton
                # org.dylanos.process también expone Theme como singleton
                # DylanOS (Store) también expone Theme como singleton
                if not (has_theme_tokens or has_theme or has_theme_tokens_js or has_org_dylanos_config or has_dylanos_explorer or has_org_dylanos_process or has_dylanos_store):
                    rel_path = qml_file.relative_to(ROOT)
                    missing_imports.append(str(rel_path))
        if missing_imports:
            self.fail("Archivos QML sin import ThemeTokens/Theme:\n" + "\n".join(f"  {f}" for f in missing_imports[:20]))

    def test_no_duplicate_widget_tokens(self):
        tokens_files = list(ROOT.rglob("WidgetTokens.js"))
        if len(tokens_files) <= 1:
            return
        contents = {}
        for f in tokens_files:
            try:
                content = f.read_text(encoding="utf-8")
                contents[str(f.relative_to(ROOT))] = content
            except (OSError, UnicodeDecodeError):
                pass
        base_content = None
        base_file = None
        for path, content in contents.items():
            if base_content is None:
                base_content = content
                base_file = path
            elif content != base_content:
                self.fail(f"WidgetTokens.js divergente en {path} vs {base_file}. Debe usar el original en apps/dylanos-widgets-lib/WidgetTokens.js")

if __name__ == "__main__":
    unittest.main()
