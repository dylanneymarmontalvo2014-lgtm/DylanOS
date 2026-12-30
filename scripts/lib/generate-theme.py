#!/usr/bin/env python3
"""Generate original, reproducible DylanOS assets. Requires Pillow only for the wallpapers."""
from pathlib import Path
import json
import math
import shutil

ROOT = Path(__file__).resolve().parents[2]


def write(path, text):
    target = ROOT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")


def wallpaper(light=False):
    from PIL import Image, ImageDraw, ImageFilter
    w, h = 1920, 1200
    # Estilo macOS Tahao: fondos naturales con capas translúcidas,
    # degradados suaves y acento crimson sutil.
    top, bottom = ((200, 210, 225), (240, 230, 235)) if light else ((10, 12, 18), (28, 20, 28))
    image = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(image)
    for y in range(h):
        f = y / h
        draw.line((0, y, w, y), fill=tuple(int(a * (1-f) + b*f) for a, b in zip(top, bottom)))
    # Capas de colinas translúcidas (estilo paisaje Tahao)
    colors = [(140, 100, 130), (180, 130, 150), (100, 90, 140), (60, 50, 90)] if light else [(50, 35, 55), (90, 45, 70), (40, 45, 80), (18, 25, 50)]
    for layer, color in enumerate(colors):
        points = [(0, h)]
        for x in range(0, w + 1, 4):
            y = h * (.30 + layer * .16) + math.sin(x/w * 3.5 + layer * 1.0) * 110 + math.cos(x/w * 2.2) * 55
            points.append((x, y))
        points.append((w, h))
        draw.polygon(points, fill=color)
        draw.line(points[1:-1], fill=tuple(min(255, c + 20) for c in color), width=2)
    # Acento crimson tenue en la parte superior (especular Tahao)
    for x in range(0, w, 2):
        y = int(h * 0.18 + math.sin(x/w * 6.28) * 40)
        draw.line((x, max(0, y-2), x, min(h-1, y+2)), fill=(220, 20, 60, 30))
    image = image.filter(ImageFilter.GaussianBlur(2.0))
    directory = ROOT / "branding/wallpapers"
    directory.mkdir(parents=True, exist_ok=True)
    image.save(directory / ("DylanOS-Light.png" if light else "DylanOS-Dark.png"))


def colors(light=False):
    name = "DylanOSLight" if light else "DylanOSDark"
    bg, base, fg, muted = ((244,245,248), (255,255,255), (32,33,43), (99,104,121)) if light else ((30,30,32), (24,24,28), (241,241,246), (161,165,184))
    rgb = lambda value: ",".join(map(str, value))
    text = f"[General]\nName={name}\nColorScheme={name}\nshadeSortColumn=true\n\n"
    for group in ["Button", "Complementary", "Header", "Tooltip", "View", "Window", "Selection"]:
        selected = group == "Selection"
        background = (220,20,60) if selected else base if group in ["View", "Button"] else bg
        foreground = (255,255,255) if selected else fg
        text += f"[Colors:{group}]\nBackgroundNormal={rgb(background)}\nBackgroundAlternate={rgb(bg)}\nForegroundNormal={rgb(foreground)}\nForegroundInactive={rgb(muted)}\nForegroundActive=220,20,60\nForegroundLink=110,166,239\nForegroundVisited=180,145,215\nForegroundNegative=236,107,120\nForegroundNeutral=220,177,101\nForegroundPositive=112,187,153\nDecorationFocus=220,20,60\nDecorationHover=232,55,93\n\n"
    text += f"[WM]\nactiveBackground={rgb(bg)}\nactiveForeground={rgb(fg)}\ninactiveBackground={rgb(bg)}\ninactiveForeground={rgb(muted)}\n"
    write(f"themes/colors/{name}.colors", text)


def frame(color, prefix="", x=0, y=0, edge=8, size=64, fill_opacity=None, colors=None):
    parts = []
    alpha = "" if fill_opacity is None else f' fill-opacity="{fill_opacity}"'
    paint = lambda name: (colors or {}).get(name, color)
    coords = {"topleft":(x,y,edge,edge), "top":(x+edge,y,size,edge), "topright":(x+edge+size,y,edge,edge),
              "left":(x,y+edge,edge,size), "center":(x+edge,y+edge,size,size), "right":(x+edge+size,y+edge,edge,size),
              "bottomleft":(x,y+edge+size,edge,edge), "bottom":(x+edge,y+edge+size,size,edge), "bottomright":(x+edge+size,y+edge+size,edge,edge)}
    for name, (xx, yy, w, h) in coords.items():
        corner = {"topleft": f"M0,{edge} Q0,0 {edge},0 L{edge},{edge}Z",
                  "topright": f"M0,0 Q{edge},0 {edge},{edge} L0,{edge}Z",
                  "bottomleft": f"M0,0 Q0,{edge} {edge},{edge} L{edge},0Z",
                  "bottomright": f"M0,{edge} Q{edge},{edge} {edge},0 L0,0Z"}
        if name in corner:
            parts.append(f'<path id="{prefix}{name}" transform="translate({xx},{yy})" d="{corner[name]}" fill="{paint(name)}"{alpha}/>')
        else:
            parts.append(f'<rect id="{prefix}{name}" x="{xx}" y="{yy}" width="{w}" height="{h}" fill="{paint(name)}"{alpha}/>')
    return "".join(parts)


def glass_frame_crimson(prefix="", x=0, y=0, edge=20, size=60, opacity=0.62, accent="#DC143C"):
    """Marco estilo DylanOS Crimson: vidrio líquido con línea especular superior
    blanca translúcida, bordes finos en crimson y relleno oscuro translúcido.
    Los ids mask-* se pintan opacos (KWin desenfoca solo esa región)."""
    parts = []
    coords = {"topleft": (x, y, edge, edge), "top": (x + edge, y, size, edge),
              "topright": (x + edge + size, y, edge, edge),
              "left": (x, y + edge, edge, size), "center": (x + edge, y + edge, size, size),
              "right": (x + edge + size, y + edge, edge, size),
              "bottomleft": (x, y + edge + size, edge, edge),
              "bottom": (x + edge, y + edge + size, size, edge),
              "bottomright": (x + edge + size, y + edge + size, edge, edge)}
    corners = {
        "topleft": f"M0,{edge} Q0,0 {edge},0 L{edge},{edge}Z",
        "topright": f"M0,0 Q{edge},0 {edge},{edge} L0,{edge}Z",
        "bottomleft": f"M0,0 Q0,{edge} {edge},{edge} L{edge},0Z",
        "bottomright": f"M0,{edge} Q{edge},{edge} {edge},0 L0,0Z",
    }
    for name, (xx, yy, width, height) in coords.items():
        parts.append(f'<g id="{prefix}{name}">')
        if name in corners:
            parts.append(f'<path transform="translate({xx},{yy})" d="{corners[name]}" fill="#0A0A0A" fill-opacity="{opacity}"/>')
        else:
            parts.append(f'<rect x="{xx}" y="{yy}" width="{width}" height="{height}" fill="#0A0A0A" fill-opacity="{opacity}"/>')
        if name == "top":
            parts.append(f'<rect x="{xx}" y="{yy}" width="{width}" height="1" fill="#FFFFFF" fill-opacity="0.42"/>')
            parts.append(f'<rect x="{xx}" y="{yy + 1}" width="{width}" height="1" fill="{accent}" fill-opacity="0.50"/>')
        elif name == "left":
            parts.append(f'<rect x="{xx}" y="{yy}" width="1" height="{height}" fill="{accent}" fill-opacity="0.26"/>')
        elif name == "right":
            parts.append(f'<rect x="{xx + width - 1}" y="{yy}" width="1" height="{height}" fill="{accent}" fill-opacity="0.18"/>')
        elif name == "bottom":
            parts.append(f'<rect x="{xx}" y="{yy + height - 1}" width="{width}" height="1" fill="#000000" fill-opacity="0.54"/>')
        parts.append('</g>')
    return "".join(parts)


def link_aurorae_buttons(theme):
    """Comparte un único juego versionado de iconos entre todos los temas."""
    target = ROOT / "themes/aurorae" / theme
    target.mkdir(parents=True, exist_ok=True)
    for name in ("close", "minimize", "maximize", "restore"):
        link = target / f"{name}.svg"
        if link.is_symlink() or link.exists():
            link.unlink()
        link.symlink_to(Path("../shared") / f"{name}.svg")


def aurorae():
    """Decoración de ventanas DylanOS: sin banda gris tradicional.

    El marco es negro DylanOS (#0f0f11) con esquinas redondeadas, botones
    semáforo a la izquierda y título tenue: la franja superior se funde con
    el contenido de la ventana en lugar de leerse como una barra aparte.
    Regenerable de forma aislada: `python3 scripts/lib/generate-theme.py aurorae`.
    """
    aurora = "themes/aurorae/DylanOS-Crimson"
    write(f"{aurora}/metadata.desktop", "[Desktop Entry]\nName=DylanOS Crimson\nComment=Original DylanOS window decoration\nX-KDE-PluginInfo-Name=DylanOS-Crimson\nX-KDE-PluginInfo-Version=1.0\nX-KDE-PluginInfo-Author=DylanOS\nX-KDE-PluginInfo-License=GPL-3.0-or-later\n")
    write(f"{aurora}/DylanOS-Crimsonrc", "[General]\nShadow=false\nAnimation=120\nTitleAlignment=Center\nActiveTextColor=152,154,162\nInactiveTextColor=104,106,114\n\n[Layout]\nBorderLeft=6\nBorderRight=6\nBorderBottom=6\nBorderTop=0\nTitleEdgeTop=8\nTitleEdgeBottom=8\nTitleEdgeLeft=12\nTitleEdgeRight=12\nTitleBorderLeft=0\nTitleBorderRight=0\nButtonWidth=22\nButtonHeight=22\nButtonSpacing=10\nExplicitButtonSpacer=6\n")
    write(f"{aurora}/decoration.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="110"><g opacity="0.96">' + frame("#0A0A0A", "decoration-", edge=20, size=60) + frame("#141418", "decoration-inactive-", x=120, edge=20, size=60) + '</g>' + frame("#0A0A0A", "decoration-opaque-", x=240, edge=20, size=60) + frame("#141418", "decoration-opaque-inactive-", x=360, edge=20, size=60) + frame("white", "mask-", x=480, edge=20, size=60) + '</svg>')
    for name, color, glyph in [("close", "#FF5F57", "M6 6L12 12M12 6L6 12"), ("minimize", "#FEBC2E", "M5 9H13"), ("maximize", "#28C840", "M6 11V6H11M7 12H12V7"), ("restore", "#28C840", "M5 8H10V13H5Z")]:
        content = '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="26">'
        for i, state in enumerate(["active", "hover", "pressed", "inactive"]):
            content += f'<g id="{state}-center" transform="translate({i*30},0)"><rect width="22" height="22" fill="none"/><circle cx="11" cy="11" r="8" fill="{color if state != "inactive" else "#6E7079"}"/>'
            if state in ("hover", "pressed"):
                content += f'<path d="{glyph}" fill="none" stroke="#2E1A1E" stroke-width="1.6"/>'
            content += '</g>'
        write(f"themes/aurorae/shared/{name}.svg", content + '</svg>')
    light = ROOT / "themes/aurorae/DylanOS-Crimson-Light"
    light.mkdir(parents=True, exist_ok=True)
    for source in (ROOT / aurora).iterdir():
        if source.name in {"close.svg", "minimize.svg", "maximize.svg", "restore.svg"}:
            continue
        filename = source.name.replace("DylanOS-Crimsonrc", "DylanOS-Crimson-Lightrc")
        content = source.read_text().replace("DylanOS-Crimson", "DylanOS-Crimson-Light").replace("Name=DylanOS Crimson", "Name=DylanOS Crimson Light")
        content = content.replace("#0A0A0A", "#EEF0F6").replace("#141418", "#E8EAF0")
        content = content.replace("152,154,162", "32,33,43").replace("104,106,114", "99,104,121")
        (light / filename).write_text(content)
    link_aurorae_buttons("DylanOS-Crimson")
    link_aurorae_buttons("DylanOS-Crimson-Light")


def glass_frame(prefix="", x=0, y=0, edge=20, size=60, opacity=0.60, accent="#DC143C"):
    parts = []
    coords = {"topleft": (x, y, edge, edge), "top": (x + edge, y, size, edge),
              "topright": (x + edge + size, y, edge, edge),
              "left": (x, y + edge, edge, size), "center": (x + edge, y + edge, size, size),
              "right": (x + edge + size, y + edge, edge, size),
              "bottomleft": (x, y + edge + size, edge, edge),
              "bottom": (x + edge, y + edge + size, size, edge),
              "bottomright": (x + edge + size, y + edge + size, edge, edge)}
    corners = {
        "topleft": f"M0,{edge} Q0,0 {edge},0 L{edge},{edge}Z",
        "topright": f"M0,0 Q{edge},0 {edge},{edge} L0,{edge}Z",
        "bottomleft": f"M0,0 Q0,{edge} {edge},{edge} L{edge},0Z",
        "bottomright": f"M0,{edge} Q{edge},{edge} {edge},0 L0,0Z",
    }
    for name, (xx, yy, width, height) in coords.items():
        parts.append(f'<g id="{prefix}{name}">')
        if name in corners:
            parts.append(f'<path transform="translate({xx},{yy})" d="{corners[name]}" fill="#0A0A0A" fill-opacity="{opacity}"/>')
        else:
            parts.append(f'<rect x="{xx}" y="{yy}" width="{width}" height="{height}" fill="#0A0A0A" fill-opacity="{opacity}"/>')
        if name == "top":
            parts.append(f'<rect x="{xx}" y="{yy}" width="{width}" height="1" fill="#FFFFFF" fill-opacity="0.42"/>')
            parts.append(f'<rect x="{xx}" y="{yy + 1}" width="{width}" height="1" fill="{accent}" fill-opacity="0.50"/>')
        elif name == "left":
            parts.append(f'<rect x="{xx}" y="{yy}" width="1" height="{height}" fill="{accent}" fill-opacity="0.26"/>')
        elif name == "right":
            parts.append(f'<rect x="{xx + width - 1}" y="{yy}" width="1" height="{height}" fill="{accent}" fill-opacity="0.18"/>')
        elif name == "bottom":
            parts.append(f'<rect x="{xx}" y="{yy + height - 1}" width="{width}" height="1" fill="#000000" fill-opacity="0.54"/>')
        parts.append('</g>')
    return "".join(parts)


def pill_panel(theme):
    """Paneles en píldora del diseño Órbita (scripts/gen-panel-background.py).

    Ese script es la única fuente del fondo de los paneles: aquí solo se
    llama para que regenerar los temas no devuelva el marco cuadrado viejo.
    """
    import importlib.util
    spec = importlib.util.spec_from_file_location(
        "gen_panel_background", ROOT / "scripts/gen-panel-background.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    for relative in ("widgets/panel-background.svg", "translucent/widgets/panel-background.svg"):
        path = f"{theme}/{relative}"
        write(path, module.svg(*module.DESTINOS[ROOT / path]))


def plasma_glass():
    theme = "themes/plasma/DylanOS-Crimson-Glass"
    write(f"{theme}/metadata.json", json.dumps({
        "KPlugin": {"Id": "DylanOS-Crimson-Glass", "Name": "DylanOS Crimson Glass",
                    "Version": "1.0.0", "License": "GPL-3.0-or-later",
                    "Authors": [{"Name": "DylanOS"}]},
        "X-Plasma-API": "5.0",
        "X-Plasma-FallbackPackage": "DylanOS-Crimson"
    }, indent=2) + "\n")
    write(f"{theme}/metadata.desktop",
          "[Desktop Entry]\nName=DylanOS Crimson Glass\n"
          "X-KDE-PluginInfo-Name=DylanOS-Crimson-Glass\n"
          "X-KDE-PluginInfo-License=GPL-3.0-or-later\n"
          "X-Plasma-API=5.0\nX-Plasma-FallbackPackage=DylanOS-Crimson\n\n"
          "[ContrastEffect]\nenabled=true\ncontrast=0.16\nintensity=0.72\nsaturation=1.08\n\n"
          "[BlurBehindEffect]\nenabled=true\n")
    pill_panel(theme)
    for element, opacity in (("dialogs/background", 0.76),):
        hints = ('<rect id="hint-stretch-borders" width="1" height="1" fill="none"/>'
                 '<rect id="hint-apply-color-scheme" width="1" height="1" fill="none"/>')
        write(f"{theme}/{element}.svg",
              '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96">'
              + glass_frame_crimson(opacity=0.96) + hints + '</svg>')
        write(f"{theme}/translucent/{element}.svg",
              '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96">'
              + glass_frame_crimson(opacity=opacity) + hints + '</svg>')


# Vidrio Crimson-glass: cada parche del marco se pinta con un degradado y el
# alfa del conjunto, de modo que el desenfoque del compositor se vea a través.
GLASS_COLORS = {"top": "#6b5560", "topleft": "#6b5560", "topright": "#6b5560",
                "left": "#3a1424", "right": "#3a1424", "bottom": "#3a1424",
                "bottomleft": "#3a1424", "bottomright": "#3a1424",
                "center": "#171116"}


def aurorae_glass():
    """Decoración Crimson-glass: vidrio líquido para todas las ventanas.

    KWin solo desenfoca el fondo donde la decoración expone su máscara (los ids
    `mask-*`), así que el vidrio no se consigue con un efecto nuevo sino
    transluciendo los parches del marco: la barra de título y los bordes dejan
    pasar el fondo ya desenfocado. `decoration-maximized-*` sube la opacidad
    porque al maximizarse solo se pinta el centro y la legibilidad manda.
    Regenerable de forma aislada: `python3 scripts/lib/generate-theme.py aurorae-glass`.
    """
    glass = "themes/aurorae/DylanOS-Crimson-Glass"
    target = ROOT / glass
    target.mkdir(parents=True, exist_ok=True)
    for source in (ROOT / "themes/aurorae/DylanOS-Crimson").iterdir():
        if source.name == "decoration.svg" or source.name in {"close.svg", "minimize.svg", "maximize.svg", "restore.svg"}:
            continue
        filename = source.name.replace("DylanOS-Crimsonrc", "DylanOS-Crimson-Glassrc")
        content = source.read_text(encoding="utf-8").replace("DylanOS-Crimson", "DylanOS-Crimson-Glass")
        content = content.replace("Name=DylanOS Crimson", "Name=DylanOS Crimson Glass")
        content = content.replace("Comment=Original DylanOS window decoration",
                                  "Comment=Decoración de vidrio Crimson para DylanOS")
        (target / filename).write_text(content, encoding="utf-8")
    patches = (frame("#171116", "decoration-", edge=20, size=60, fill_opacity=0.42, colors=GLASS_COLORS)
               + frame("#171116", "decoration-inactive-", x=120, edge=20, size=60, fill_opacity=0.55, colors=GLASS_COLORS)
               + frame("#0A0A0A", "decoration-opaque-", x=240, edge=20, size=60)
               + frame("#141418", "decoration-opaque-inactive-", x=360, edge=20, size=60)
               + frame("white", "mask-", x=480, edge=20, size=60))
    write(f"{glass}/decoration.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="110">' + patches + '</svg>')
    link_aurorae_buttons("DylanOS-Crimson-Glass")


# Vidrio Crimson-glass Light: mismos parches translúcidos sobre fondo claro.
GLASS_LIGHT_COLORS = {"top": "#9c8498", "topleft": "#9c8498", "topright": "#9c8498",
                      "left": "#8e2a44", "right": "#8e2a44", "bottom": "#8e2a44",
                      "bottomleft": "#8e2a44", "bottomright": "#8e2a44",
                      "center": "#eef0f6"}


def aurorae_glass_light():
    """Decoración Crimson-glass Light: vidrio translúcido sobre fondo claro.

    Misma estrategia que el glass oscuro (parches translúcidos + máscara
    opaca) pero con colores claros para el esquema DylanOSLight.
    Regenerable de forma aislada: `python3 scripts/lib/generate-theme.py aurorae-glass-light`.
    """
    glass = "themes/aurorae/DylanOS-Crimson-Glass-Light"
    target = ROOT / glass
    target.mkdir(parents=True, exist_ok=True)
    for source in (ROOT / "themes/aurorae/DylanOS-Crimson-Glass").iterdir():
        if source.name == "decoration.svg" or source.name in {"close.svg", "minimize.svg", "maximize.svg", "restore.svg"}:
            continue
        filename = source.name.replace("DylanOS-Crimson-Glassrc", "DylanOS-Crimson-Glass-Lightrc")
        content = source.read_text(encoding="utf-8").replace("DylanOS-Crimson-Glass", "DylanOS-Crimson-Glass-Light")
        content = content.replace("Name=DylanOS Crimson", "Name=DylanOS Crimson Glass Light")
        content = content.replace("ActiveTextColor=152,154,162", "ActiveTextColor=32,33,43")
        content = content.replace("InactiveTextColor=104,106,114", "InactiveTextColor=99,104,121")
        (target / filename).write_text(content, encoding="utf-8")
    patches = (frame("#eef0f6", "decoration-", edge=20, size=60, fill_opacity=0.42, colors=GLASS_LIGHT_COLORS)
               + frame("#eef0f6", "decoration-inactive-", x=120, edge=20, size=60, fill_opacity=0.55, colors=GLASS_LIGHT_COLORS)
               + frame("#e8eaf0", "decoration-opaque-", x=240, edge=20, size=60)
               + frame("#e8eaf0", "decoration-opaque-inactive-", x=360, edge=20, size=60)
               + frame("white", "mask-", x=480, edge=20, size=60))
    write(f"{glass}/decoration.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="110">' + patches + '</svg>')


def main():
    for light in (False, True):
        colors(light)
    write("themes/plasma/DylanOS-Crimson/metadata.json", json.dumps({"KPlugin":{"Id":"DylanOS-Crimson", "Name":"DylanOS Crimson", "Version":"1.0.0", "License":"GPL-3.0-or-later", "Authors":[{"Name":"DylanOS"}]}}, indent=2))
    write("themes/plasma/DylanOS-Crimson/metadata.desktop", "[Desktop Entry]\nName=DylanOS Crimson\nX-KDE-PluginInfo-Name=DylanOS-Crimson\nX-KDE-PluginInfo-License=GPL-3.0-or-later\n\n[ContrastEffect]\nenabled=false\n\n[BlurBehindEffect]\nenabled=true\n")
    pill_panel("themes/plasma/DylanOS-Crimson")
    for element in ("dialogs/background",):
        write(f"themes/plasma/DylanOS-Crimson/{element}.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80">' + glass_frame_crimson(edge=16, size=48, opacity=0.90) + '<rect id="hint-stretch-borders" width="1" height="1" fill="none"/><rect id="hint-apply-color-scheme" width="1" height="1" fill="none"/></svg>')
        write(f"themes/plasma/DylanOS-Crimson/translucent/{element}.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80"><g opacity="0.84">' + glass_frame_crimson(edge=16, size=48, opacity=0.80) + '</g><rect id="hint-stretch-borders" width="1" height="1" fill="none"/><rect id="hint-apply-color-scheme" width="1" height="1" fill="none"/></svg>')
    aurorae()
    plasma_glass()
    aurorae_glass()
    aurorae_glass_light()


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "aurorae":
        aurorae()
    elif len(sys.argv) > 1 and sys.argv[1] in ("crimson-glass", "aurorae-glass"):
        plasma_glass()
        aurorae_glass()
    elif len(sys.argv) > 1 and sys.argv[1] == "aurorae-glass-light":
        aurorae_glass_light()
    else:
        main()
