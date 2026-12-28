#!/usr/bin/env python3
"""Genera el fondo de los paneles de los estilos de Plasma Crimson y Crimson Glass.

El dock es una placa de radio 24 (prefijo south-, el que Plasma usa para un
panel inferior). El marco base sin prefijo tiene radio 10: Plasma lo usa al
cargar cada panel, antes de conocer su borde, y fija el grosor mínimo con la
suma de sus bordes superior e inferior; con 24+24 la barra superior de 26 px
quedaba guardada a 48 en cada inicio de sesión (la barra mínima es de 20 px). El SVG
tiene las piezas que Plasma usa para estirar el marco (esquinas, bordes y
centro), la máscara para el desenfoque, la sombra y los márgenes del contenido.

El relleno lleva `data-dylanos="relleno"`: DylanOS Configuration (Crimson
Glass) copia este SVG a la carpeta del usuario y solo cambia esa opacidad,
según la transparencia de paneles que se elija. El marco north-* de la
barra superior tiene opacidad independiente del dock y un tinte carmesí.

Uso: scripts/gen-panel-background.py  (reescribe los SVG de los dos estilos)
"""
from pathlib import Path

R = 24          # radio de la placa del dock (prefijo south-)
R_BASE = 10     # marco base: 2*R_BASE no debe superar la barra mínima (20 px)
C = 8           # lado de las piezas que se estiran
S = 12          # cuánto sale la sombra del panel (más suave que antes)
BORDE = 0.18    # una sola línea de vidrio translúcido
SOMBRA = 0.22   # sombra más suave y difusa
ESPECULAR = "#DC143C"  # línea especular superior en crimson
MARGEN = 6      # margen del contenido; con 0 KWin pinta rayas de sombra arriba de las islas
MARGEN_GRUESO = 2  # Plasma le suma smallSpacing (4): 6 px en total
HUECO_FLOTANTE = 2  # separación del dock flotante con el borde de la pantalla

ROOT = Path(__file__).resolve().parents[1]
DESTINOS = {}
for estilo in ('DylanOS-Crimson', 'DylanOS-Crimson-Glass'):
    # (dock, barra superior): vidrio más transparente que el de la referencia.
    DESTINOS[ROOT / f'themes/plasma/{estilo}/widgets/panel-background.svg'] = (0.42, 0.36)
    DESTINOS[ROOT / f'themes/plasma/{estilo}/translucent/widgets/panel-background.svg'] = (0.34, 0.29)

ESQUINAS = {
    # nombre: (signo x, signo y) desde el centro del arco hacia afuera
    'topleft': (-1, -1),
    'topright': (1, -1),
    'bottomleft': (-1, 1),
    'bottomright': (1, 1),
}


def n(v):
    return f'{v:.3f}'.rstrip('0').rstrip('.')


def frame(ox, oy, prefijo, cuerpo, r=R):
    """Las nueve piezas del marco con la esquina superior izquierda en (ox, oy)."""
    partes = []
    xs = {'left': (ox, r), 'mid': (ox + r, C), 'right': (ox + r + C, r)}
    ys = {'top': (oy, r), 'mid': (oy + r, C), 'bottom': (oy + r + C, r)}
    nombres = {
        ('left', 'top'): 'topleft', ('mid', 'top'): 'top', ('right', 'top'): 'topright',
        ('left', 'mid'): 'left', ('mid', 'mid'): 'center', ('right', 'mid'): 'right',
        ('left', 'bottom'): 'bottomleft', ('mid', 'bottom'): 'bottom', ('right', 'bottom'): 'bottomright',
    }
    for (cx, cy), nombre in nombres.items():
        x, w = xs[cx]
        y, h = ys[cy]
        partes.append(cuerpo(prefijo + nombre, nombre, x, y, w, h))
    return '\n'.join(partes)


def arco(cx, cy, sx, sy, r):
    """Cuarto de círculo de radio r alrededor de (cx, cy) hacia la esquina (sx, sy)."""
    a = (cx + sx * r, cy)
    b = (cx, cy + sy * r)
    barrido = 1 if sx * sy > 0 else 0
    return a, b, barrido


def pieza_panel(opacidad):
    def cuerpo(elemento, nombre, x, y, w, h):
        caja = f'<rect x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}" fill="none"/>'
        relleno = f'class="ColorScheme-Background" fill="currentColor" fill-opacity="{opacidad}" data-dylanos="relleno"'
        banda = 'top' if nombre.startswith('top') else 'bottom' if nombre.startswith('bottom') else 'mid'
        tinte = f'fill="url(#dock-crimson-tint-{banda})"'
        borde = f'class="ColorScheme-Text" fill="currentColor" fill-opacity="{BORDE}"'
        if nombre in ESQUINAS:
            sx, sy = ESQUINAS[nombre]
            cx = x if sx > 0 else x + w
            cy = y if sy > 0 else y + h
            r = w  # las esquinas son cuadrados del lado del radio
            (ax, ay), (bx, by), bar = arco(cx, cy, sx, sy, r)
            (ax2, ay2), (bx2, by2), _ = arco(cx, cy, sx, sy, r - 1)
            fondo = f'<path {relleno} d="M{n(cx)},{n(cy)} L{n(ax)},{n(ay)} A{r},{r} 0 0 {bar} {n(bx)},{n(by)} Z"/>'
            color = fondo.replace(relleno, tinte)
            linea = (f'<path {borde} d="M{n(ax)},{n(ay)} A{r},{r} 0 0 {bar} {n(bx)},{n(by)} '
                     f'L{n(bx2)},{n(by2)} A{r - 1},{r - 1} 0 0 {1 - bar} {n(ax2)},{n(ay2)} Z"/>')
            return f'<g id="{elemento}">{caja}{fondo}{color}{linea}</g>'
        fondo = f'<rect {relleno} x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}"/>'
        color = fondo.replace(relleno, tinte)
        linea = ''
        if nombre == 'top':
            # Único filo especular, continuo con el arco lateral.
            linea = f'<rect class="ColorScheme-Text" fill="currentColor" fill-opacity="0.26" x="{n(x)}" y="{n(y)}" width="{n(w)}" height="1"/>'
        elif nombre == 'bottom':
            linea = f'<rect {borde} x="{n(x)}" y="{n(y + h - 1)}" width="{n(w)}" height="1"/>'
        elif nombre == 'left':
            linea = f'<rect {borde} x="{n(x)}" y="{n(y)}" width="1" height="{n(h)}"/>'
        elif nombre == 'right':
            linea = f'<rect {borde} x="{n(x + w - 1)}" y="{n(y)}" width="1" height="{n(h)}"/>'
        return f'<g id="{elemento}">{caja}{fondo}{color}{linea}</g>'
    return cuerpo


def pieza_mascara(elemento, nombre, x, y, w, h):
    if nombre in ESQUINAS:
        sx, sy = ESQUINAS[nombre]
        cx = x if sx > 0 else x + w
        cy = y if sy > 0 else y + h
        (ax, ay), (bx, by), bar = arco(cx, cy, sx, sy, w)
        return (f'<path id="{elemento}" fill="#000" d="M{n(cx)},{n(cy)} L{n(ax)},{n(ay)} '
                f'A{w},{w} 0 0 {bar} {n(bx)},{n(by)} Z"/>')
    return f'<rect id="{elemento}" fill="#000" x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}"/>'


def paradas(inicio):
    """La sombra empieza en el borde del panel (offset `inicio`) y se desvanece hacia afuera."""
    pasos = [(0.0, 1.0), (0.25, 0.55), (0.5, 0.25), (0.75, 0.08), (1.0, 0.0)]
    out = [f'<stop offset="0" stop-color="#000" stop-opacity="0"/>',
           f'<stop offset="{n(max(inicio - 0.001, 0))}" stop-color="#000" stop-opacity="0"/>']
    for t, a in pasos:
        out.append(f'<stop offset="{n(inicio + (1 - inicio) * t)}" stop-color="#000" stop-opacity="{n(SOMBRA * a)}"/>')
    return ''.join(out)


def sombra(ox, oy):
    """Marco de sombra: esquinas de (S+R) y bordes de grueso S+R; lo de adentro queda transparente."""
    L = S + R
    defs = []
    piezas = []
    inicio = R / L
    xs = {'left': (ox, L), 'mid': (ox + L, C), 'right': (ox + L + C, L)}
    ys = {'top': (oy, L), 'mid': (oy + L, C), 'bottom': (oy + L + C, L)}
    nombres = {
        ('left', 'top'): 'topleft', ('mid', 'top'): 'top', ('right', 'top'): 'topright',
        ('left', 'mid'): 'left', ('mid', 'mid'): 'center', ('right', 'mid'): 'right',
        ('left', 'bottom'): 'bottomleft', ('mid', 'bottom'): 'bottom', ('right', 'bottom'): 'bottomright',
    }
    for (cx_, cy_), nombre in nombres.items():
        x, w = xs[cx_]
        y, h = ys[cy_]
        gid = f'sombra-{nombre}'
        caja = f'<rect x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}" fill="none"/>'
        if nombre == 'center':
            piezas.append(f'<g id="shadow-center">{caja}</g>')
            continue
        if nombre in ESQUINAS:
            sx, sy = ESQUINAS[nombre]
            cx = x if sx > 0 else x + w
            cy = y if sy > 0 else y + h
            defs.append(f'<radialGradient id="{gid}" gradientUnits="userSpaceOnUse" cx="{n(cx)}" cy="{n(cy)}" r="{L}">{paradas(inicio)}</radialGradient>')
        else:
            if nombre == 'top':
                x1, y1, x2, y2 = x, y + h, x, y
            elif nombre == 'bottom':
                x1, y1, x2, y2 = x, y, x, y + h
            elif nombre == 'left':
                x1, y1, x2, y2 = x + w, y, x, y
            else:
                x1, y1, x2, y2 = x, y, x + w, y
            defs.append(f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" x1="{n(x1)}" y1="{n(y1)}" x2="{n(x2)}" y2="{n(y2)}">{paradas(inicio)}</linearGradient>')
        piezas.append(f'<g id="shadow-{nombre}">{caja}<rect x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}" fill="url(#{gid})"/></g>')
    return defs, piezas


def pistas(prefijo, x0, y0, margen, color, margen_h=None):
    """Rectángulos «hint»: su alto/ancho le dice a Plasma cuánto mide cada margen."""
    e = 1e-8
    margen_h = margen if margen_h is None else margen_h
    return '\n'.join([
        f'<rect id="{prefijo}hint-top-margin" x="{x0}" y="{y0}" width="4" height="{margen}" fill="{color}"/>',
        f'<rect id="{prefijo}hint-bottom-margin" x="{x0 + 6}" y="{y0}" width="4" height="{margen}" fill="{color}"/>',
        f'<rect id="{prefijo}hint-left-margin" x="{x0 + 12}" y="{y0}" width="{margen_h}" height="4" fill="{color}"/>',
        f'<rect id="{prefijo}hint-right-margin" x="{x0 + 24}" y="{y0}" width="{margen_h}" height="4" fill="{color}"/>',
    ]) + (
        '' if prefijo == 'north-' else '\n' + '\n'.join([
            f'<rect id="{prefijo}hint-top-inset" x="{x0}" y="{y0 + 10}" width="4" height="{e}" fill="#0f0"/>',
            f'<rect id="{prefijo}hint-bottom-inset" x="{x0 + 6}" y="{y0 + 10}" width="4" height="{e}" fill="#0f0"/>',
            f'<rect id="{prefijo}hint-left-inset" x="{x0 + 12}" y="{y0 + 10}" width="{e}" height="4" fill="#0f0"/>',
            f'<rect id="{prefijo}hint-right-inset" x="{x0 + 24}" y="{y0 + 10}" width="{e}" height="4" fill="#0f0"/>',
        ])
    )


def barra_superior(opacidad):
    partes = []
    for nombre, x, y, w, h in (
        ('topleft', 0, 0, 1, 1), ('top', 1, 0, 8, 1), ('topright', 9, 0, 1, 1),
        ('left', 0, 1, 1, 8), ('center', 1, 1, 8, 8), ('right', 9, 1, 1, 8),
        ('bottomleft', 0, 9, 1, 1), ('bottom', 1, 9, 8, 1), ('bottomright', 9, 9, 1, 1),
    ):
        # Contorno nativo independiente del dock: base de color adaptable al
        # tema + tinte carmesí ligero y un filo especular de un solo píxel.
        box = f'x="{x + 180}" y="{y}" width="{w}" height="{h}"'
        base = f'<rect {box} class="ColorScheme-Background" fill="currentColor" fill-opacity="{opacidad}" data-dylanos="relleno-superior"/>'
        tint = f'<rect {box} fill="url(#north-crimson-glass-tint)"/>'
        line = ''
        if nombre.startswith('top'):
            line = f'<rect {box} fill="#ffffff" fill-opacity="0.20"/>'
        elif nombre.startswith('bottom'):
            line = f'<rect {box} fill="{ESPECULAR}" fill-opacity="0.36"/>'
        partes.append(f'<g id="north-{nombre}">{base}{tint}{line}</g>')
        # La máscara debe ser sólida incluso si el material es translúcido:
        # KWin la usa para calcular la región del blur. KSvg la busca como
        # «mask-» + prefijo (mask-north-center), no como north-mask-*.
        partes.append(f'<rect id="mask-north-{nombre}" x="{x + 180}" y="{y + 20}" width="{w}" height="{h}" fill="#fff"/>')
    partes.append(pistas('north-', 140, 45, 1e-8, '#f0f'))
    return '\n'.join(partes)


def flotante(x0, y0):
    """Prefijo floating-: Plasma separa el dock flotante del borde con estos márgenes.

    Sin él usa 8 px fijos; el dock queda a 2 px del borde inferior.
    Las piezas no se pintan (Plasma solo mide el prefijo), por eso van vacías.
    """
    partes = []
    for nombre, x, y in (('topleft', 0, 0), ('top', 1, 0), ('topright', 2, 0),
                         ('left', 0, 1), ('center', 1, 1), ('right', 2, 1),
                         ('bottomleft', 0, 2), ('bottom', 1, 2), ('bottomright', 2, 2)):
        partes.append(f'<rect id="floating-{nombre}" x="{x0 + x}" y="{y0 + y}" width="1" height="1" fill="none"/>')
    partes.append(pistas('floating-', x0 + 40, y0, HUECO_FLOTANTE, '#0ff'))
    return '\n'.join(partes)


def svg(opacidad, opacidad_superior):
    lado = 2 * R + C
    lado_sombra = 2 * (S + R) + C
    defs_sombra, piezas_sombra = sombra(0, lado + 20)
    mascara_x = lado + 20
    pistas_y = lado + 20 + lado_sombra + 20
    sur_y = pistas_y + 60
    ancho = max(mascara_x + lado, lado_sombra, 200)
    alto = sur_y + lado + 60
    e = 1e-8
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<!-- Generado por scripts/gen-panel-background.py: no lo edites a mano. -->
<svg xmlns="http://www.w3.org/2000/svg" width="{ancho}" height="{alto}" viewBox="0 0 {ancho} {alto}">
<defs>
<style type="text/css" id="current-color-scheme">
.ColorScheme-Text {{ color:#232629; }}
.ColorScheme-Background {{ color:#eff0f1; }}
</style>
{''.join(defs_sombra)}
<linearGradient id="dock-crimson-tint-top" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#DC143C" stop-opacity="0.09"/>
 <stop offset="1" stop-color="#DC143C" stop-opacity="0.045"/>
</linearGradient>
<linearGradient id="dock-crimson-tint-mid" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#DC143C" stop-opacity="0.045"/>
 <stop offset="1" stop-color="#DC143C" stop-opacity="0.025"/>
</linearGradient>
<linearGradient id="dock-crimson-tint-bottom" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#DC143C" stop-opacity="0.025"/>
 <stop offset="1" stop-color="#DC143C" stop-opacity="0.01"/>
</linearGradient>
<linearGradient id="north-crimson-glass-tint" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#DC143C" stop-opacity="0.11"/>
 <stop offset="0.5" stop-color="#DC143C" stop-opacity="0.035"/>
 <stop offset="1" stop-color="#DC143C" stop-opacity="0.08"/>
</linearGradient>
</defs>
{frame(0, 0, '', pieza_panel(opacidad), R_BASE)}
{barra_superior(opacidad_superior)}
{frame(mascara_x, 0, 'mask-', pieza_mascara, R_BASE)}
{frame(0, sur_y, 'south-', pieza_panel(opacidad))}
{frame(mascara_x, sur_y, 'mask-south-', pieza_mascara)}
{pistas('south-', 0, sur_y + lado + 20, MARGEN, '#f0f')}
{flotante(60, sur_y + lado + 20)}
{chr(10).join(piezas_sombra)}
<rect id="hint-stretch-borders" x="180" y="{pistas_y}" width="1" height="1" fill="none"/>
<rect id="thick-center" x="120" y="{pistas_y + 30}" width="16" height="16" fill="#800080"/>
{pistas('', 0, pistas_y, MARGEN, '#f0f')}
{pistas('thick-', 40, pistas_y + 30, MARGEN_GRUESO, '#800080')}
<rect id="shadow-hint-top-margin" x="150" y="{pistas_y}" width="2" height="{S}" fill="#f0f"/>
<rect id="shadow-hint-bottom-margin" x="154" y="{pistas_y}" width="2" height="{S}" fill="#f0f"/>
<rect id="shadow-hint-left-margin" x="158" y="{pistas_y}" width="{S}" height="2" fill="#f0f"/>
<rect id="shadow-hint-right-margin" x="158" y="{pistas_y + 4}" width="{S}" height="2" fill="#f0f"/>
<rect id="shadow-hint-top-inset" x="150" y="{pistas_y + 20}" width="2" height="{e}" fill="#0f0"/>
<rect id="shadow-hint-bottom-inset" x="154" y="{pistas_y + 20}" width="2" height="{e}" fill="#0f0"/>
<rect id="shadow-hint-left-inset" x="158" y="{pistas_y + 20}" width="{e}" height="2" fill="#0f0"/>
<rect id="shadow-hint-right-inset" x="162" y="{pistas_y + 20}" width="{e}" height="2" fill="#0f0"/>
</svg>
'''


if __name__ == '__main__':
    for destino, opacidad in DESTINOS.items():
        destino.parent.mkdir(parents=True, exist_ok=True)
        destino.write_text(svg(*opacidad), encoding='utf-8')
        print(destino.relative_to(ROOT))
