#!/usr/bin/env python3
"""Renderiza capturas del escritorio DylanOS con estilo DylanOS Crimson.

Usa PySide6 offscreen para renderizar SVGs de aurorae, paneles y componentes
QML clave. Guarda PNG en artifacts/crimson-qa/.
"""
import sys
import os
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from PySide6.QtCore import QRectF, Qt
from PySide6.QtGui import QImage, QPainter, QColor, QFont, QGuiApplication
from PySide6.QtSvg import QSvgRenderer

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "artifacts" / "crimson-qa"
OUT.mkdir(parents=True, exist_ok=True)


def render_svg(svg_path, out_path, size=512):
    """Renderiza un SVG a PNG con transparencia."""
    renderer = QSvgRenderer(str(svg_path))
    if not renderer.isValid():
        print(f"  [WARN] SVG inválido: {svg_path}")
        return False
    img = QImage(size, size, QImage.Format_ARGB32_Premultiplied)
    img.fill(Qt.transparent)
    painter = QPainter(img)
    renderer.render(painter, QRectF(0, 0, size, size))
    painter.end()
    img.save(str(out_path))
    print(f"  [OK] {out_path.name}")
    return True


def render_aurorae():
    """Renderiza la decoración de ventana Aurorae (crimson style)."""
    svg = ROOT / "themes/aurorae/DylanOS-Crimson/decoration.svg"
    out = OUT / "aurorae-decoration.png"
    render_svg(svg, out, 600)

    for btn in ("close", "minimize", "maximize", "restore"):
        svg = ROOT / f"themes/aurorae/shared/{btn}.svg"
        out = OUT / f"aurorae-{btn}.png"
        render_svg(svg, out, 120)


def render_panel_backgrounds():
    """Renderiza fondos de panel Crimson y Crimson Glass."""
    for estilo in ("DylanOS-Crimson", "DylanOS-Crimson-Glass"):
        for variant in ("widgets", "translucent/widgets"):
            svg = ROOT / f"themes/plasma/{estilo}/{variant}/panel-background.svg"
            out = OUT / f"panel-{estilo}-{variant.replace('/', '-')}.png"
            render_svg(svg, out, 400)


def render_composed_desktop():
    """Compone una imagen de escritorio simulada con los elementos Crimson."""
    W, H = 1280, 800
    img = QImage(W, H, QImage.Format_ARGB32_Premultiplied)
    img.fill(QColor("#0A0A0A"))
    p = QPainter(img)
    p.setRenderHint(QPainter.Antialiasing, True)

    # Fondo wallpaper style (colinas translúcidas + crimson tenue)
    for y in range(H // 2):
        f = y / (H / 2)
        color = QColor(
            int(10 * (1 - f) + 40 * f),
            int(10 * (1 - f) + 30 * f),
            int(18 * (1 - f) + 50 * f),
        )
        p.setPen(color)
        p.drawLine(0, y, W, y)
    for y in range(H // 2, H):
        f = (y - H / 2) / (H / 2)
        color = QColor(
            int(40 * (1 - f) + 10 * f),
            int(30 * (1 - f) + 8 * f),
            int(50 * (1 - f) + 12 * f),
        )
        p.setPen(color)
        p.drawLine(0, y, W, y)

    # === Dock inferior (estilo Crimson) ===
    dock_h = 124
    dock_y = H - dock_h - 20
    dock_r = 32
    dock_grad = QColor(10, 10, 10, 204)
    p.setBrush(dock_grad)
    p.setPen(QColor(77, 255, 255, 60))
    p.drawRoundedRect(340, dock_y, 600, dock_h, dock_r, dock_r)

    # Línea especular superior del dock
    p.setPen(QColor(255, 255, 255, 120))
    p.drawLine(342, dock_y + 2, 936, dock_y + 2)
    p.setPen(QColor(220, 20, 60, 120))
    p.drawLine(342, dock_y + 3, 936, dock_y + 3)

    # Iconos del dock simulados
    icon_size = 64
    icon_y = dock_y + (dock_h - icon_size) // 2 + 8
    apps = [
        ("#DC143C", "E"),
        ("#1E90FF", "W"),
        ("#007ACC", "C"),
        ("#DC143C", "A"),
        ("#FF5F57", "S"),
        ("#28C840", "X"),
        ("#FEBC2E", "K"),
    ]
    x = 370
    for color, label in apps:
        p.setBrush(QColor(color))
        p.setPen(Qt.NoPen)
        p.drawRoundedRect(x, icon_y, icon_size, icon_size, 14, 14)
        p.setPen(QColor(255, 255, 255))
        p.setFont(QFont("Inter", 20, QFont.Bold))
        p.drawText(x, icon_y, icon_size, icon_size, Qt.AlignCenter, label)
        x += icon_size + 14

    # === Panel superior: isla central ===
    isla_w = 320
    isla_h = 52
    isla_x = (W - isla_w) // 2
    isla_y = 14
    isla_r = isla_h // 2
    p.setBrush(QColor(10, 10, 10, 230))
    p.setPen(QColor(255, 255, 255, 25))
    p.drawRoundedRect(isla_x, isla_y, isla_w, isla_h, isla_r, isla_r)

    # Reloj en la isla
    p.setPen(QColor(255, 255, 255))
    p.setFont(QFont("Inter", 18, QFont.DemiBold))
    p.drawText(isla_x + 100, isla_y, 120, isla_h, Qt.AlignVCenter | Qt.AlignLeft, "14:43")
    p.setPen(QColor(179, 179, 179))
    p.setFont(QFont("Inter", 11))
    p.drawText(isla_x + 100, isla_y + isla_h // 2, 120, isla_h // 2, Qt.AlignVCenter | Qt.AlignLeft, "17 dic 2026")

    # === Panel superior: botón menú (izquierda) ===
    menu_r = 26
    menu_x = 20
    menu_y = 14
    p.setBrush(QColor(10, 10, 10, 230))
    p.setPen(QColor(255, 255, 255, 25))
    p.drawEllipse(menu_x, menu_y, menu_r * 2, menu_r * 2)
    p.setPen(QColor(220, 20, 60))
    p.setBrush(QColor(220, 20, 60, 40))
    p.drawEllipse(menu_x + 4, menu_y + 4, (menu_r - 4) * 2, (menu_r - 4) * 2)
    p.setPen(QColor(255, 255, 255))
    p.setFont(QFont("Inter", 14, QFont.Bold))
    p.drawText(menu_x, menu_y, menu_r * 2, menu_r * 2, Qt.AlignCenter, "D")

    # === Panel superior: píldora derecha ===
    pill_w = 340
    pill_h = 52
    pill_x = W - pill_w - 20
    pill_y = 14
    pill_r = pill_h // 2
    p.setBrush(QColor(10, 10, 10, 230))
    p.setPen(QColor(255, 255, 255, 25))
    p.drawRoundedRect(pill_x, pill_y, pill_w, pill_h, pill_r, pill_r)

    # Íconos de sistema en la píldora
    p.setFont(QFont("Inter", 16))
    sys_icons = ["🔍", "📶", "🔊", "🔋", "⚙"]
    sx = pill_x + 20
    for icon in sys_icons:
        p.setPen(QColor(255, 255, 255, 200))
        p.drawText(sx, pill_y, 40, pill_h, Qt.AlignCenter, icon)
        sx += 48

    # === Widget Órbita (derecha del escritorio) ===
    orbita_x = W - 260
    orbita_y = H - 380
    orbita_r = 140
    p.setBrush(QColor(10, 10, 10, 190))
    p.setPen(QColor(255, 255, 255, 20))
    p.drawRoundedRect(orbita_x, orbita_y, 240, 340, 20, 20)

    # Anillo del día
    p.setPen(QColor(220, 20, 60, 60))
    p.setBrush(Qt.NoBrush)
    p.drawEllipse(orbita_x + 50, orbita_y + 50, orbita_r, orbita_r)

    # Reloj del orbita
    p.setPen(QColor(255, 255, 255))
    p.setFont(QFont("Inter", 32, QFont.Light))
    p.drawText(orbita_x + 30, orbita_y + 130, 180, 60, Qt.AlignCenter, "14:43")
    p.setPen(QColor(179, 179, 179))
    p.setFont(QFont("Inter", 13))
    p.drawText(orbita_x + 30, orbita_y + 195, 180, 30, Qt.AlignCenter, "miércoles, 17 de diciembre")

    # Burbujas CPU/Mem/Disco
    p.setFont(QFont("Inter", 11, QFont.DemiBold))
    medidores = [("CPU", 68, QColor(220, 20, 60)), ("Memoria", 82, QColor(255, 90, 120)), ("Disco", 45, QColor(179, 179, 179))]
    my = orbita_y + 250
    for i, (label, pct, color) in enumerate(medidores):
        mx = orbita_x + 30 + i * 76
        p.setBrush(QColor(0, 0, 0, 100))
        p.setPen(QColor(255, 255, 255, 30))
        p.drawRoundedRect(mx, my, 60, 60, 30, 30)
        p.setPen(color)
        p.drawText(mx, my, 60, 30, Qt.AlignCenter, f"{pct}%")
        p.setPen(QColor(179, 179, 179))
        p.setFont(QFont("Inter", 9))
        p.drawText(mx, my + 30, 60, 25, Qt.AlignCenter, label)
        p.setFont(QFont("Inter", 11, QFont.DemiBold))

    p.end()
    out = OUT / "escritorio-crimson-completo.png"
    img.save(str(out))
    print(f"  [OK] {out.name}")


def render_window_mockup():
    """Renderiza una ventana simulada con decoración Aurorae Crimson."""
    W, H = 700, 500
    img = QImage(W, H, QImage.Format_ARGB32_Premultiplied)
    img.fill(QColor("#0A0A0A"))
    p = QPainter(img)
    p.setRenderHint(QPainter.Antialiasing, True)

    # Fondo de ventana (contenido)
    p.setBrush(QColor(18, 18, 22))
    p.setPen(Qt.NoPen)
    p.drawRoundedRect(0, 28, W, H, 16, 16)

    # Decoración de ventana (marco Aurorae)
    # Borde superior translúcido
    p.setBrush(QColor(10, 10, 10, 150))
    p.setPen(QColor(255, 255, 255, 80))
    p.drawRoundedRect(0, 0, W, 28, 16, 16)
    p.drawRect(0, 14, W, 14)  # relleno bajo los bordes redondeados

    # Línea especular superior
    p.setPen(QColor(255, 255, 255, 100))
    p.drawLine(6, 2, W - 6, 2)
    p.setPen(QColor(220, 20, 60, 120))
    p.drawLine(6, 3, W - 6, 3)

    # Título
    p.setPen(QColor(152, 154, 162))
    p.setFont(QFont("Inter", 11))
    p.drawText(40, 0, 200, 28, Qt.AlignVCenter | Qt.AlignLeft, "DylanOS Configuration")

    # Botones semáforo (izquierda, Crimson 22px)
    btn_r = 11
    btns = [
        (12, QColor(255, 95, 87), "✕"),
        (38, QColor(254, 188, 46), "–"),
        (64, QColor(40, 200, 64), "□"),
    ]
    for x, color, symbol in btns:
        p.setBrush(color)
        p.setPen(Qt.NoPen)
        p.drawEllipse(x, 8, btn_r * 2, btn_r * 2)
        p.setPen(QColor(46, 26, 30, 150))
        p.setFont(QFont("Inter", 10, QFont.Bold))
        p.drawText(x, 8, btn_r * 2, btn_r * 2, Qt.AlignCenter, symbol)

    # Contenido simulado
    p.setPen(QColor(245, 245, 250))
    p.setFont(QFont("Inter", 13))
    p.drawText(40, 80, 400, 30, Qt.AlignLeft, "Personalización — Estilo DylanOS Crimson")
    p.setPen(QColor(170, 174, 192))
    p.setFont(QFont("Inter", 11))
    items = [
        "Vidrio líquido activado",
        "Esquinas grandes: 20-26 px",
        "Botones semáforo: 22 px",
        "Paneles: opacidad 0.88 / 0.72",
        "Acento crimson: #DC143C",
    ]
    yy = 130
    for item in items:
        p.drawText(40, yy, 300, 24, Qt.AlignLeft, "•  " + item)
        yy += 34

    p.end()
    out = OUT / "ventana-crimson-aurorae.png"
    img.save(str(out))
    print(f"  [OK] {out.name}")


def main():
    app = QGuiApplication([])
    print("=== Renderizando capturas Crimson ===")
    print("\n-- Aurorae --")
    render_aurorae()
    print("\n-- Paneles --")
    render_panel_backgrounds()
    print("\n-- Escritorio compuesto --")
    render_composed_desktop()
    print("\n-- Mockup de ventana --")
    render_window_mockup()
    print(f"\nCapturas guardadas en: {OUT}")
    for f in sorted(OUT.iterdir()):
        print(f"  {f.name} ({f.stat().st_size} bytes)")


if __name__ == "__main__":
    main()