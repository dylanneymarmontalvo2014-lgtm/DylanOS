"""Neofetch de DylanOS Console: el resumen se dibuja completo y en su sitio.

En la ISO 1.1.0-pre-beta lo que se tecleaba al abrir la consola aparecía
encima del logo y descolocaba las líneas: neowofetch leía el tamaño de la
ventana de la entrada estándar (\\e[14t) y `kitty +kitten icat` activaba el
protocolo de teclado de Kitty («6;;116u…» en el prompt). Además el logo salía
pixelado y la primera fila de colores parecía desplazada.
"""
from __future__ import annotations

import base64
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / "configs/neofetch/config.conf"
BASHRC = ROOT / "configs/bash/dylanos.bashrc"
LOGO = ROOT / "branding/logo.png"

# Sustitutos de las funciones de neowofetch que el config reemplaza: el config
# guarda la original con otro nombre y la llama cuando no puede hacerlo mejor.
STUBS = """
get_window_size() { term_width=111; term_height=222; echo ORIGINAL_SIZE; }
display_image() { echo ORIGINAL_DISPLAY; }
"""


def ejecutar_bash(script: str, **entorno) -> subprocess.CompletedProcess:
    env = {"PATH": os.environ["PATH"], "LC_ALL": "C", **entorno}
    return subprocess.run(["bash", "-c", script], capture_output=True, env=env,
                          check=False, stdin=subprocess.DEVNULL)


class ConfigNeofetchTest(unittest.TestCase):
    def test_config_is_valid_bash_and_keeps_its_contract(self):
        self.assertEqual(subprocess.run(["bash", "-n", str(CONFIG)]).returncode, 0)
        texto = CONFIG.read_text(encoding="utf-8")
        self.assertIn('image_backend="kitty"', texto)
        self.assertIn('package_minimal="on"', texto)
        self.assertNotIn("info cols", texto)
        self.assertNotIn("\\u2588", texto)

    def test_color_rows_have_seven_visible_blocks_each(self):
        salida = ejecutar_bash(STUBS + f'source "{CONFIG}"; __dylanos_bloques 1 7; echo; '
                               "__dylanos_bloques 9 15").stdout.decode()
        filas = salida.splitlines()
        self.assertEqual(len(filas), 2)
        for fila, primero in zip(filas, (1, 9)):
            self.assertEqual(fila.count("█"), 21, fila)
            self.assertIn(f"\x1b[38;5;{primero}m", fila)
            self.assertNotIn("\x1b[38;5;0m", fila)
            self.assertNotIn("\x1b[38;5;8m", fila)

    def test_window_size_never_reads_standard_input(self):
        # Sin /dev/tty con píxeles se usa la original; jamás `read` de stdin.
        salida = ejecutar_bash(STUBS + f'source "{CONFIG}"; get_window_size; '
                               'echo "$term_width $term_height"')
        self.assertEqual(salida.stdout.decode().split(), ["ORIGINAL_SIZE", "111", "222"])
        cuerpo = CONFIG.read_text(encoding="utf-8").split("get_window_size() {", 1)[1]
        cuerpo = cuerpo.split("\n}\n", 1)[0]
        self.assertIn("TIOCGWINSZ", cuerpo)
        self.assertNotIn("14t", cuerpo)
        self.assertNotIn("read -t", cuerpo)

    def test_loading_the_config_twice_does_not_recurse(self):
        salida = ejecutar_bash(STUBS + f'source "{CONFIG}"; source "{CONFIG}"; '
                               "get_window_size; image_backend=ascii; display_image",
                               )
        self.assertEqual(salida.returncode, 0, salida.stderr)
        self.assertEqual(salida.stdout.decode().split(), ["ORIGINAL_SIZE", "ORIGINAL_DISPLAY"])

    def test_kitty_image_is_written_without_icat_or_replies(self):
        with tempfile.TemporaryDirectory() as temporal:
            imagen = Path(temporal) / "logo.png"
            contenido = os.urandom(9000)
            imagen.write_bytes(contenido)
            script = (STUBS + f'source "{CONFIG}"; image_backend=kitty; image="{imagen}"; '
                      "width=280; height=280; font_width=10; font_height=20; "
                      "xoffset=0; yoffset=0; display_image")
            salida = ejecutar_bash(script).stdout
        self.assertTrue(salida.startswith(b"\x1b7\x1b[1;1H"), salida[:20])
        self.assertTrue(salida.endswith(b"\x1b8"))
        self.assertNotIn(b"ORIGINAL_DISPLAY", salida)
        bloques = re.findall(rb"\x1b_G([^;]*);([^\x1b]*)\x1b\\", salida)
        self.assertGreater(len(bloques), 1)
        self.assertEqual(bloques[0][0], b"f=100,a=T,q=2,C=1,c=28,r=14,m=1")
        self.assertTrue(all(control == b"m=1" for control, _ in bloques[1:-1]))
        self.assertEqual(bloques[-1][0], b"m=0")
        datos = base64.b64decode(b"".join(trozo for _, trozo in bloques))
        self.assertEqual(datos, contenido)

    @unittest.skipUnless(shutil.which("convert"), "ImageMagick no está instalado")
    def test_thumbnail_is_smooth_square_and_cached(self):
        with tempfile.TemporaryDirectory() as temporal:
            script = (STUBS + f'source "{CONFIG}"; thumbnail_dir="{temporal}"; '
                      f'image="{LOGO}"; width=280; height=280; make_thumbnail; echo "$image"')
            ruta = Path(ejecutar_bash(script).stdout.decode().strip())
            self.assertTrue(ruta.is_file(), ruta)
            self.assertTrue(ruta.name.startswith("dylanos-lanczos-280-280-"))
            medidas = subprocess.run(["identify", "-format", "%w %h", str(ruta)],
                                     capture_output=True, text=True, check=True).stdout
            self.assertEqual(medidas.split(), ["280", "280"])
            # Lanczos deja bordes con tonos intermedios; -scale solo repetía
            # los colores del PNG pequeño.
            colores = subprocess.run(["identify", "-format", "%k", str(ruta)],
                                     capture_output=True, text=True, check=True).stdout
            originales = subprocess.run(["identify", "-format", "%k", str(LOGO)],
                                        capture_output=True, text=True, check=True).stdout
            self.assertGreater(int(colores), int(originales))


class BashrcNeofetchTest(unittest.TestCase):
    def test_echo_is_off_only_while_neofetch_draws(self):
        texto = BASHRC.read_text(encoding="utf-8")
        bloque = texto.split('if [ "${SHLVL}" -eq 1 ]', 1)[1].split("\nfi", 1)[0]
        lineas = [linea.strip() for linea in bloque.splitlines()]
        apagar = lineas.index("stty -echo 2>/dev/null")
        dibujar = lineas.index("neofetch")
        restaurar = next(i for i, linea in enumerate(lineas) if 'stty "$__dyl_tty"' in linea)
        self.assertLess(apagar, dibujar)
        self.assertLess(dibujar, restaurar)
        self.assertIn('__dyl_tty="$(stty -g 2>/dev/null)"', lineas[:apagar])

    def test_tip_prints_command_and_description_without_padding(self):
        texto = BASHRC.read_text(encoding="utf-8")
        funcion = "__dylanos_tip()" + texto.split("__dylanos_tip()", 1)[1].split("\n}\n", 1)[0] + "\n}\n"
        colores = "_DYL_ROSE=; _DYL_WHITE=; _DYL_OFF=\n"
        for _ in range(12):
            salida = ejecutar_bash(colores + funcion + "__dylanos_tip", LC_ALL="C.UTF-8")
            linea = salida.stdout.decode().rstrip("\n")
            self.assertRegex(linea, r"^─── Tip de DylanOS  \S.*\S  ·  \S")
            self.assertNotIn("   ", linea.split("Tip de DylanOS  ", 1)[1])


if __name__ == "__main__":
    unittest.main()
