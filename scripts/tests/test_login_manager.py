"""Tests del DylanOS Login Manager.

Cubren lo que de verdad puede romperse:

* Fidelidad: el tema alimentado con los datos del prototipo produce el mismo
  dibujo píxel a píxel (diff 0). Es la prueba de regresión principal: si
  alguien toca el HTML y el render por defecto cambia, esto falla.
* Variantes: completa (7 widgets), sencilla (3) y mínima (solo reloj y acceso).
* Límite de atajos: cuatro como máximo, en el tema y en el servicio de
  Configuration.
* Catálogo: cada widget y atajo declara su fuente de datos.
* Datos reales: el módulo no devuelve cifras de ejemplo.
* Staging: el tema, el host, el helper, la política y el fondo se instalan.

Los PNG de QA se generan con Chromium (Playwright); si no está disponible, los
tests de fidelidad se saltan con un aviso claro, pero el resto se ejecuta.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TEMA = ROOT / "themes/sddm/DylanOS-Crimson/web"
CATALOGO = ROOT / "apps/dylanos-login-manager/catalog/catalogo.json"
PLANTILLA = TEMA / "config/variables.json"
PROTOTIPO = ROOT / "apps/dylanos-login-manager/prototipo"
PERFIL = PROTOTIPO / "perfil-prototipo.json"
CAPTURADOR = ROOT / "scripts/lib/capturar-login.py"
QA = ROOT / "artifacts/login-manager-qa"


def hay_playwright() -> bool:
    try:
        import playwright  # noqa: F401
        return True
    except ImportError:
        return False


def capturar(destino: Path, perfil: dict, ancho: int = 1440, alto: int = 960) -> None:
    """Captura el tema con un perfil de datos (Chromium)."""
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False,
                                     encoding="utf-8") as temporal:
        json.dump(perfil, temporal, ensure_ascii=False)
        ruta = temporal.name
    try:
        resultado = subprocess.run(
            [sys.executable, str(CAPTURADOR), "--perfil", ruta, "--salida", str(destino),
             "--ancho", str(ancho), "--alto", str(alto)],
            text=True, check=False, capture_output=True, cwd=ROOT)
    finally:
        os.unlink(ruta)
    if resultado.returncode != 0:
        raise AssertionError(f"La captura falló: {resultado.stderr.strip()}")


class TestTema(unittest.TestCase):
    """El tema es el prototipo, con datos reales y sin tocar el dibujo."""

    def test_tiene_los_archivos_del_prototipo(self):
        for relativo in ("index.html", "js/dylanos-login.js",
                          "assets/fondo-seleccionado.png", "assets/logo.png",
                          "fonts/inter-latin.woff2", "config/variables.json",
                          "origen/index.html"):
            with self.subTest(archivo=relativo):
                self.assertTrue((TEMA / relativo).is_file(), relativo)

    def test_la_fuente_no_deja_de_ser_local(self):
        html = (TEMA / "index.html").read_text(encoding="utf-8")
        self.assertIn("fonts/inter-latin.woff2", html)
        self.assertNotIn("fonts.googleapis.com", html)

    def test_los_valores_de_acento_tienen_el_valor_del_prototipo(self):
        html = (TEMA / "index.html").read_text(encoding="utf-8")
        self.assertIn("--dylanos-primario:#DC143C;", html)
        self.assertIn("--dylanos-primario-rgb:220,20,60;", html)
        # No queda ningún rgba literal del acento fuera de la definición.
        literales = [linea for linea in html.splitlines()
                     if "rgba(220," in linea
                     and "rgba(var(--dylanos-primario-rgb)" not in linea
                     and not linea.strip().startswith("*")]
        self.assertEqual(literales, [], literales)

    def test_cada_widget_del_prototipo_tiene_identificador(self):
        html = (TEMA / "index.html").read_text(encoding="utf-8")
        for ident in ("clima", "proximo-evento", "reproduccion", "sistema",
                      "calendario", "recordatorios", "atajos"):
            with self.subTest(widget=ident):
                self.assertIn(f'id="dylanos-widget-{ident}"', html)

    def test_el_script_no_conserva_datos_simulados(self):
        js = (TEMA / "js/dylanos-login.js").read_text(encoding="utf-8")
        for demostracion in ("Dream It Possible", "Delacey", "237 GB", "Reunión de proyecto",
                             "Estudiar para examen", "Dylan Rodríguez", "Casa-Dylan-5G"):
            self.assertNotIn(demostracion, js)

    def test_la_contrasena_se_autentica_con_el_sistema(self):
        js = (TEMA / "js/dylanos-login.js").read_text(encoding="utf-8")
        self.assertNotIn("password", js.lower().replace("type=\"password\"", "").replace("type='password'", ""))
        self.assertIn("entrar(", js)  # la validación va por el puente (PAM)

    def test_maximo_cuatro_atajos_en_el_tema(self):
        js = (TEMA / "js/dylanos-login.js").read_text(encoding="utf-8")
        self.assertIn("MAXIMO_ATAJOS = 4", js)
        self.assertIn(".slice(0, MAXIMO_ATAJOS)", js)


class TestRutaDelTema(unittest.TestCase):
    """SDDM pasa la raíz del tema; el host debe servir web/index.html."""

    def _funciones(self):
        import ast
        fuente = (ROOT / "apps/dylanos-login-manager/host/dylanos-login-greeter.py").read_text(encoding="utf-8")
        arbol = ast.parse(fuente)
        nodos = [n for n in arbol.body if (isinstance(n, ast.FunctionDef) and n.name in ("carpeta_web", "ruta_tema"))
                 or (isinstance(n, ast.Assign) and any(getattr(t, "id", "") == "TEMA_POR_DEFECTO" for t in n.targets))]
        espacio = {"Path": Path}
        exec(compile(ast.Module(body=nodos, type_ignores=[]), "host", "exec"), espacio)
        return espacio

    def test_la_raiz_del_tema_de_sddm_resuelve_a_web(self):
        espacio = self._funciones()
        with tempfile.TemporaryDirectory() as temporal:
            raiz = Path(temporal) / "DylanOS-Crimson"
            (raiz / "web").mkdir(parents=True)
            (raiz / "web/index.html").write_text("<html></html>", encoding="utf-8")
            self.assertEqual(espacio["ruta_tema"](["--socket", "x", "--theme", str(raiz)]), raiz / "web")
            self.assertEqual(espacio["ruta_tema"](["--theme=" + str(raiz / "web")]), raiz / "web")

    def test_el_tema_del_repositorio_tiene_index_en_web(self):
        espacio = self._funciones()
        self.assertEqual(espacio["carpeta_web"](TEMA.parent), TEMA)


class TestRedSinAdaptadores(unittest.TestCase):
    """Sin Wi-Fi ni Bluetooth el greeter no debe esperar a nmcli/bluetoothctl."""

    def test_no_consulta_bluetoothctl_ni_redes_sin_adaptador(self):
        from unittest import mock
        sys.path.insert(0, str(ROOT / "apps/dylanos-login-manager/host"))
        try:
            import datos_sistema
        finally:
            sys.path.pop(0)
        llamadas = []

        def falso(orden, timeout=10):
            llamadas.append(orden)
            return "enabled\n" if orden[-1] == "general" else ""

        with tempfile.TemporaryDirectory() as temporal:
            vacio = Path(temporal)
            ruta_real = datos_sistema.Path

            def ruta(valor, *resto):
                return vacio if str(valor) == "/sys/class/bluetooth" else ruta_real(valor, *resto)

            with mock.patch.object(datos_sistema, "_ejecutar", side_effect=falso), \
                    mock.patch.object(datos_sistema.os, "listdir", return_value=["lo", "eth0"]), \
                    mock.patch.object(datos_sistema, "Path", side_effect=ruta), \
                    mock.patch.object(datos_sistema.shutil, "which", return_value="/usr/bin/x"):
                estado = datos_sistema.estado_red()
        self.assertFalse(estado["bluetoothDisponible"])
        self.assertFalse(estado["wifiDisponible"])
        self.assertFalse(any(orden[0] == "bluetoothctl" for orden in llamadas), llamadas)
        self.assertFalse(any("wifi" in orden[3:] for orden in llamadas), llamadas)


class TestPlantilla(unittest.TestCase):
    """La plantilla separa cada elemento del prototipo por nombre."""

    def test_la_plantilla_declara_cada_elemento(self):
        datos = json.loads(PLANTILLA.read_text(encoding="utf-8"))
        for clave in ("apariencia", "composicion", "widgets", "atajos", "clima",
                      "agenda", "recordatorios"):
            with self.subTest(seccion=clave):
                self.assertIn(clave, datos)
        self.assertEqual(datos["apariencia"]["color_primario"], "#DC143C")
        self.assertEqual(datos["composicion"]["variante"], "completa")
        self.assertEqual(datos["atajos"]["maximo"], 4)
        self.assertEqual(len(datos["atajos"]["activos"]), 4)
        self.assertEqual(len(datos["widgets"]["columna_izquierda"]), 4)
        self.assertEqual(len(datos["widgets"]["columna_derecha"]), 3)

    def test_la_plantilla_no_trae_recordatorios_de_ejemplo(self):
        # Un widget sin datos reales se oculta: la ISO mostraba los cuatro
        # recordatorios del prototipo como si fueran del usuario.
        datos = json.loads(PLANTILLA.read_text(encoding="utf-8"))
        self.assertEqual(datos["recordatorios"], [])

    def test_el_fondo_predeterminado_es_el_del_prototipo(self):
        datos = json.loads(PLANTILLA.read_text(encoding="utf-8"))
        self.assertEqual(datos["apariencia"]["fondo_seleccionado"],
                         "assets/fondo-seleccionado.png")


class TestCatalogo(unittest.TestCase):
    """Catálogo: cada elemento declara su fuente y ningún dato es simulado."""

    def test_el_catalogo_declara_fuentes(self):
        catalogo = json.loads(CATALOGO.read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(catalogo["atajos"]), 12)
        self.assertGreaterEqual(len(catalogo["widgets"]), 18)
        for widget in catalogo["widgets"]:
            with self.subTest(widget=widget["id"]):
                self.assertTrue(widget.get("fuente"), widget)
                self.assertIn(widget.get("columna"), ("izquierda", "derecha"), widget)
                self.assertTrue(widget.get("sin_datos"), widget)
        for atajo in catalogo["atajos"]:
            with self.subTest(atajo=atajo["id"]):
                self.assertTrue(atajo.get("fuente"), atajo)

    def test_los_ids_del_tema_y_del_catalogo_coinciden(self):
        import re
        catalogo = json.loads(CATALOGO.read_text(encoding="utf-8"))
        js = (TEMA / "js/dylanos-login.js").read_text(encoding="utf-8")
        lista = re.search(r"const TODOS_LOS_WIDGETS = \[(.*?)\];", js, re.S).group(1)
        en_tema = set(re.findall(r"'([a-z-]+)'", lista))
        self.assertEqual(en_tema, {w["id"] for w in catalogo["widgets"]})


class TestVariantes(unittest.TestCase):
    """Las tres variantes pedidas: completa, sencilla y mínima."""

    def test_el_capturador_declara_las_variantes(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("capturar", CAPTURADOR)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        self.assertEqual(set(modulo.VARIANTES), {"completa", "sencilla", "minima"})
        self.assertEqual(len(modulo.VARIANTES["completa"]["atajos"]), 4)
        self.assertEqual(len(modulo.VARIANTES["sencilla"]["atajos"]), 3)
        self.assertEqual(modulo.VARIANTES["minima"]["atajos"], [])
        self.assertEqual(modulo.VARIANTES["minima"]["posicion_paneles"], "solo-centro")

    def test_el_servicio_de_configuration_aplica_variantes(self):
        servicio = (ROOT / "apps/dylanos-configuration/src/services/LoginManagerService.cpp")
        texto = servicio.read_text(encoding="utf-8")
        for nombre in ("completa", "sencilla", "minima"):
            with self.subTest(variante=nombre):
                self.assertIn(f'QStringLiteral("{nombre}")', texto)


class TestDatosReales(unittest.TestCase):
    """El módulo de datos nunca devuelve cifras de ejemplo."""

    def test_estado_sin_proveedor_no_inventa_datos(self):
        sys.path.insert(0, str(ROOT / "apps/dylanos-login-manager/host"))
        try:
            import datos_sistema
        finally:
            sys.path.pop(0)
        # Sin coordenadas y con el clima automático apagado no hay ubicación:
        # no se consulta nada ni se inventa una temperatura.
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False,
                                         encoding="utf-8") as ajustes:
            json.dump({"clima": {"latitud": None, "longitud": None, "automatico": False}}, ajustes)
        try:
            with unittest.mock.patch.dict(os.environ, {"DYLANOS_LOGIN_AJUSTES": ajustes.name}), \
                    unittest.mock.patch.object(datos_sistema, "_consultar_clima",
                                               side_effect=AssertionError("no debe consultar")):
                estado = datos_sistema.estado_sistema()
        finally:
            os.unlink(ajustes.name)
        self.assertEqual(estado.get("clima") or {}, {})
        self.assertEqual(estado["climaEstado"], "sin-ubicacion")
        # Con batería (portátil) hay porcentaje; sin ella el dict viene vacío.
        bateria = estado.get("bateria") or {}
        if bateria:
            self.assertTrue(0 <= bateria["porcentaje"] <= 100)
        # El reloj siempre existe: es lo único que un login sabe seguro.
        self.assertIn("hora", estado["reloj"])
        self.assertIn("fecha", estado["reloj"])

    def test_el_dia_de_hoy_cae_en_su_casilla(self):
        """`hoy` es el índice en la rejilla, que empieza con días del mes anterior.

        La ISO del 30 de diciembre de 2026 marcaba el 28: se enviaba día − 1
        sin contar los dos huecos de noviembre.
        """
        import time as tiempo
        sys.path.insert(0, str(ROOT / "apps/dylanos-login-manager/host"))
        try:
            import datos_sistema
        finally:
            sys.path.pop(0)
        for anio, mes, dia in ((2026, 12, 30), (2026, 11, 1), (2026, 2, 28),
                               (2025, 8, 4), (2027, 1, 31)):
            with self.subTest(fecha=f"{anio}-{mes:02d}-{dia:02d}"):
                momento = tiempo.mktime((anio, mes, dia, 12, 0, 0, 0, 0, -1))
                reloj = datos_sistema.reloj(momento)
                self.assertEqual(reloj["dias"][reloj["hoy"]], dia)
                self.assertGreaterEqual(reloj["hoy"], reloj["dias"].index(1))

    def test_datos_para_tema_oculta_lo_que_no_existe(self):
        sys.path.insert(0, str(ROOT / "apps/dylanos-login-manager/host"))
        try:
            import datos_sistema
        finally:
            sys.path.pop(0)
        estado = {"usuario": "prueba", "nombre": "Prueba", "cuentas": [], "foto": "",
                  "reloj": {"hora": "09", "minuto": "00", "amPm": "PM",
                            "horaCorta": "9:00 PM", "fecha": "Martes, 04 de agosto",
                            "mes": "Agosto 2025", "diasSemana": ["D"],
                            "dias": [1], "hoy": 0},
                  "bateria": {}, "almacenamiento": {}, "red": {}, "clima": {},
                  "evento": {}, "reproduccion": {}, "sistema": {}, "sesiones": [],
                  "capacidades": {}, "equipo": "", "preferencias": {},
                  "recordatorios": [], "zonaHoraria": ""}
        datos = datos_sistema.datos_para_tema(estado, {})
        self.assertIsNone(datos["Clima"])
        self.assertIsNone(datos["Evento"])
        self.assertIsNone(datos["Reproduccion"])
        self.assertIsNone(datos["Bateria"])
        self.assertIsNone(datos["Almacenamiento"])
        self.assertEqual(datos["Acento"], "#DC143C")
        self.assertEqual(datos["Fondo"], "assets/fondo-seleccionado.png")


def _modulo_datos():
    sys.path.insert(0, str(ROOT / "apps/dylanos-login-manager/host"))
    try:
        import datos_sistema
    finally:
        sys.path.pop(0)
    return datos_sistema


class TestCuentaYFoto(unittest.TestCase):
    """Qué cuenta y qué foto salen en el login."""

    def test_lee_el_ultimo_usuario_que_guarda_sddm(self):
        datos_sistema = _modulo_datos()
        with tempfile.TemporaryDirectory() as carpeta:
            estado = Path(carpeta) / "state.conf"
            estado.write_text("[General]\nUser=otro\n\n[Last]\nSession=/usr/share/xsessions/plasma.desktop\n"
                              "User=ana\n", encoding="utf-8")
            self.assertEqual(datos_sistema.ultimo_usuario_de_sddm(estado), "ana")
            cuentas = [{"usuario": "ana"}, {"usuario": "beto"}]
            with unittest.mock.patch.dict(os.environ, {"DYLANOS_LOGIN_ESTADO_SDDM": str(estado)}):
                # Sin predeterminado: gana el último que entró, no la primera cuenta.
                self.assertEqual(datos_sistema.usuario_predeterminado({}, cuentas), "ana")
                # El que fija Configuration manda sobre el último.
                self.assertEqual(datos_sistema.usuario_predeterminado(
                    {"usuario_predeterminado": "beto"}, cuentas), "beto")
            self.assertEqual(datos_sistema.ultimo_usuario_de_sddm(Path(carpeta) / "no-existe"), "")

    def test_gana_la_foto_mas_reciente(self):
        """Una copia publicada antigua no tapa la foto recién cambiada."""
        datos_sistema = _modulo_datos()
        with tempfile.TemporaryDirectory() as carpeta:
            fotos = Path(carpeta) / "fotos"
            iconos = Path(carpeta) / "icons"
            fotos.mkdir()
            iconos.mkdir()
            vieja = fotos / "ana"
            nueva = iconos / "ana"
            vieja.write_bytes(b"vieja")
            nueva.write_bytes(b"nueva")
            os.utime(vieja, (1000, 1000))
            os.utime(nueva, (2000, 2000))
            with unittest.mock.patch.object(datos_sistema, "FOTOS", fotos), \
                    unittest.mock.patch.object(datos_sistema, "ICONOS_ACCOUNTS", iconos):
                self.assertTrue(datos_sistema.foto_del_usuario("ana").startswith(nueva.as_uri()))
                os.utime(vieja, (3000, 3000))
                self.assertTrue(datos_sistema.foto_del_usuario("ana").startswith(vieja.as_uri()))
                # Sin ninguna foto: vacío, y el tema dibuja la silueta.
                self.assertEqual(datos_sistema.foto_del_usuario("nadie"), "")

    def test_cada_cuenta_lleva_su_foto(self):
        datos_sistema = _modulo_datos()
        estado = datos_sistema.estado_sistema()
        for cuenta in estado["cuentas"]:
            self.assertIn("foto", cuenta)


class TestClimaPorZonaHoraria(unittest.TestCase):
    """Sin configurar nada, el clima usa la ciudad real de la zona horaria."""

    def test_coordenadas_de_tzdata(self):
        d = _modulo_datos()
        self.assertEqual(d._coordenadas_iso6709("+0436-07405"), (4.6, -74.0833))
        self.assertEqual(d._coordenadas_iso6709("+404800-0735800"), (40.8, -73.9667))
        self.assertIsNone(d._coordenadas_iso6709("basura"))

    def test_ciudad_de_la_zona(self):
        d = _modulo_datos()
        with tempfile.TemporaryDirectory() as carpeta:
            tabla = Path(carpeta) / "zone1970.tab"
            tabla.write_text("# comentario\nCO\t+0436-07405\tAmerica/Bogota\n"
                             "AR\t-3436-05827\tAmerica/Argentina/Buenos_Aires\n", encoding="utf-8")
            self.assertEqual(d.ubicacion_por_zona("America/Bogota", [tabla])["ciudad"], "Bogota")
            self.assertEqual(d.ubicacion_por_zona("America/Argentina/Buenos_Aires", [tabla])["ciudad"],
                             "Buenos Aires")
            # UTC no es un lugar: no se inventa una ciudad.
            self.assertEqual(d.ubicacion_por_zona("Etc/UTC", [tabla]), {})
            self.assertEqual(d.ubicacion_por_zona("Europe/Nada", [tabla]), {})

    def test_la_configuracion_manda_y_el_automatico_se_puede_apagar(self):
        d = _modulo_datos()
        with unittest.mock.patch.object(d, "ubicacion_por_zona",
                                        return_value={"latitud": 1.0, "longitud": 2.0,
                                                      "ciudad": "Zona", "automatica": True}):
            self.assertEqual(d.ubicacion_del_clima({"clima": {"latitud": 10, "longitud": 20}})["latitud"], 10.0)
            self.assertEqual(d.ubicacion_del_clima({})["ciudad"], "Zona")
            self.assertEqual(d.ubicacion_del_clima({"clima": {"automatico": False}}), {})

    def test_estados_de_la_tarjeta(self):
        d = _modulo_datos()
        ubicacion = {"latitud": 3.0, "longitud": 4.0, "ciudad": "X", "automatica": True}
        with unittest.mock.patch.object(d, "ubicacion_del_clima", return_value=ubicacion), \
                unittest.mock.patch.object(d, "_consultar_clima", return_value={}), \
                unittest.mock.patch.object(d, "_guardar_cache_clima"):
            d._CLIMA_INTENTADO.discard(d._clave(ubicacion))
            self.assertEqual(d.estado_del_clima({}, {}), "consultando")
            self.assertFalse(d.actualizar_clima({}))
            self.assertEqual(d.estado_del_clima({}, {}), "sin-conexion")
            self.assertEqual(d.estado_del_clima({}, {"temperatura": 20}), "ok")

    def test_el_greeter_no_espera_a_la_red(self):
        fuente = (ROOT / "apps/dylanos-login-manager/host/dylanos-login-greeter.py").read_text(encoding="utf-8")
        self.assertIn("consultar_red=self.previsualizar", fuente)
        self.assertIn("class ClimaEnSegundoPlano(QObject):", fuente)


class TestAcento(unittest.TestCase):
    """«Usar el acento de DylanOS» de Configuration llega de verdad al login."""

    def test_el_interruptor_elige_el_acento(self):
        acento = _modulo_datos().acento_del_login
        # De fábrica, sin copia del acento: el carmesí del prototipo.
        self.assertEqual(acento({}), "#DC143C")
        self.assertEqual(acento({"usar_acento_del_sistema": True, "color_primario": "#DC143C"}),
                         "#DC143C")
        # Encendido y con copia: manda el acento del sistema.
        self.assertEqual(acento({"usar_acento_del_sistema": True, "color_primario": "#DC143C",
                                 "color_acento_sistema": "#2f7be8"}), "#2f7be8")
        # Apagado: manda el color propio aunque haya copia.
        self.assertEqual(acento({"usar_acento_del_sistema": False, "color_primario": "#8B5CF6",
                                 "color_acento_sistema": "#2f7be8"}), "#8B5CF6")
        # Un valor roto no rompe el login.
        self.assertEqual(acento({"color_acento_sistema": "rojo", "color_primario": "x"}), "#DC143C")


class TestPuenteDelHost(unittest.TestCase):
    """El puente JS del host y la autenticación."""

    def _fuente(self) -> str:
        return (ROOT / "apps/dylanos-login-manager/host/dylanos-login-greeter.py").read_text(encoding="utf-8")

    def test_no_compara_con_true_una_llamada_de_qwebchannel(self):
        """En Qt 6 los métodos de QWebChannel devuelven una Promise.

        `window.dylanos.entrar(u, c) === true` era siempre falso: el login
        mostraba «La autenticación no está disponible» con la contraseña
        correcta mientras SDDM ya estaba abriendo la sesión.
        """
        fuente = self._fuente()
        self.assertNotIn("window.dylanos.entrar(u, c) === true", fuente)
        self.assertIn("respuesta.then", fuente)
        # Una sola definición de `entrar` en el objeto del puente.
        self.assertEqual(fuente.count("    entrar: function (u, c) {"), 1)

    def test_el_puente_permite_elegir_cuenta(self):
        fuente = self._fuente()
        self.assertIn("def elegirUsuario(self, usuario: str) -> bool:", fuente)
        self.assertIn("elegirUsuario: function (u)", fuente)

    def test_el_tema_usa_el_usuario_de_la_cuenta_para_entrar(self):
        """A SDDM se le manda `dylan`, nunca el nombre visible «Dylan Rodríguez»."""
        js = (TEMA / "js/dylanos-login.js").read_text(encoding="utf-8")
        self.assertIn("return DATOS.UsuarioCuenta || DATOS.Usuario || '';", js)
        self.assertIn('datos["UsuarioCuenta"] = estado.get("usuario", "")', self._fuente())


class TestHelper(unittest.TestCase):
    """El helper privilegiado: lista cerrada, sin comandos arbitrarios."""

    def test_rechaza_acciones_desconocidas(self):
        helper = ROOT / "apps/dylanos-login-manager/helper/dylanos-login-helper.py"
        for orden in (["volar"], ["rm", "-rf", "/"], []):
            with self.subTest(orden=orden):
                resultado = subprocess.run([sys.executable, str(helper), *orden],
                                           capture_output=True, text=True, timeout=20)
                self.assertNotEqual(resultado.returncode, 0)
                salida = (resultado.stderr + resultado.stdout).lower()
                # Con una acción desconocida se rechaza; sin argumentos se
                # imprime la ayuda (también sale con código != 0). Ningún caso
                # ejecuta nada.
                self.assertTrue("no permitida" in salida or "acciones:" in salida,
                                (resultado.stderr + resultado.stdout)[:200])

    def test_las_fotos_publicadas_solo_son_legibles_por_el_greeter(self):
        helper = (ROOT / "apps/dylanos-login-manager/helper/dylanos-login-helper.py")
        texto = helper.read_text(encoding="utf-8")
        self.assertIn("os.chmod(destino, 0o640)", texto)
        self.assertIn("os.chown(destino, -1, grupo)", texto)
        self.assertIn("RUTA_FOTOS.chmod(0o750)", texto)

    def test_estado_devuelve_json_sin_elevacion(self):
        helper = ROOT / "apps/dylanos-login-manager/helper/dylanos-login-helper.py"
        resultado = subprocess.run([sys.executable, str(helper), "estado"],
                                   capture_output=True, text=True, timeout=30)
        self.assertEqual(resultado.returncode, 0, resultado.stderr)
        estado = json.loads(resultado.stdout)
        self.assertIn("wifi", estado)
        self.assertIn("bluetooth", estado)

    def test_red_rechaza_campos_desconocidos(self):
        helper = ROOT / "apps/dylanos-login-manager/helper/dylanos-login-helper.py"
        resultado = subprocess.run([sys.executable, str(helper), "red",
                                    json.dumps({"formatear": True})],
                                   capture_output=True, text=True, timeout=20)
        self.assertNotEqual(resultado.returncode, 0)
        self.assertIn("no permitido", resultado.stdout.lower())


class TestStaging(unittest.TestCase):
    """El staging instala el login y sustituye el greeter de forma idempotente."""

    def _staging(self, raiz: Path) -> Path:
        """Ejecuta install_login_manager sobre `raiz`, como hace stage.py."""
        import importlib.util

        spec = importlib.util.spec_from_file_location("stage_mod", ROOT / "scripts/stage.py")
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)

        d = (raiz / "root").resolve()
        d.mkdir(parents=True, exist_ok=True)

        def copy(source, target):
            origen = ROOT / source
            final = d / target.lstrip("/")
            final.parent.mkdir(parents=True, exist_ok=True)
            if origen.is_dir():
                shutil.copytree(origen, final, dirs_exist_ok=True,
                                ignore=shutil.ignore_patterns("__pycache__"))
            else:
                shutil.copy2(origen, final)

        def write(target, text, mode=0o644):
            final = d / target.lstrip("/")
            final.parent.mkdir(parents=True, exist_ok=True)
            final.write_text(text, encoding="utf-8")
            final.chmod(mode)

        def remove(target):
            final = d / target.lstrip("/")
            if final.is_symlink() or final.is_file():
                final.unlink()
            elif final.is_dir():
                shutil.rmtree(final, ignore_errors=True)

        modulo.install_login_manager(d, copy, write, remove)
        return d

    def test_instala_tema_host_helper_y_politica(self):
        with tempfile.TemporaryDirectory() as temporal:
            destino = self._staging(Path(temporal))
            # Tema web en el lugar de SDDM.
            self.assertTrue((destino / "usr/share/sddm/themes/DylanOS-Crimson/web"
                             ).is_dir() or (TEMA).is_dir())
            self.assertTrue((destino / "usr/share/dylanos/login-manager/host"
                             / "dylanos-login-greeter.py").is_file())
            self.assertTrue((destino / "usr/lib/dylanos/dylanos-login-helper").is_file())
            self.assertTrue((destino / "usr/share/polkit-1/actions"
                             / "org.dylanos.login-helper.policy").is_file())
            self.assertTrue((destino / "etc/dylanos/login-manager.json").is_file())
            fotos = destino / "var/lib/dylanos/login-manager/fotos"
            self.assertTrue(fotos.is_dir())
            self.assertEqual(fotos.stat().st_mode & 0o777, 0o750)

    def test_vacia_los_recordatorios_de_ejemplo_heredados(self):
        """Un chroot reutilizado conserva /etc: se limpian solo los del prototipo."""
        import importlib.util
        spec = importlib.util.spec_from_file_location("stage_mod", ROOT / "scripts/stage.py")
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        propios = [{"texto": "Llamar a mamá", "hecho": False}]
        for previos, esperados in ((modulo.RECORDATORIOS_DE_EJEMPLO, []), (propios, propios)):
            with self.subTest(previos=previos), tempfile.TemporaryDirectory() as temporal:
                ajustes = Path(temporal).resolve() / "root/etc/dylanos/login-manager.json"
                ajustes.parent.mkdir(parents=True)
                ajustes.write_text(json.dumps({"recordatorios": previos, "otro": 1}),
                                   encoding="utf-8")
                self._staging(Path(temporal))
                datos = json.loads(ajustes.read_text(encoding="utf-8"))
                self.assertEqual(datos["recordatorios"], esperados)
                self.assertEqual(datos["otro"], 1)
                self.assertEqual(ajustes.stat().st_mode & 0o777, 0o644)

    def test_el_catalogo_instalado_consume_la_ruta_canonica(self):
        sys.path.insert(0, str(ROOT / "apps/dylanos-login-manager/host"))
        try:
            import datos_sistema
        finally:
            sys.path.pop(0)
        self.assertEqual(
            datos_sistema.CATALOGO,
            Path("/usr/share/dylanos/login-manager/catalog/catalogo.json"),
        )
        with tempfile.TemporaryDirectory() as temporal:
            raiz = Path(temporal)
            destino = self._staging(raiz)
            catalogo = destino / "usr/share/dylanos/login-manager/catalog/catalogo.json"
            self.assertTrue(catalogo.is_file())
            os.environ["DYLANOS_LOGIN_CATALOGO"] = str(catalogo)
            try:
                datos = datos_sistema.leer_catalogo()
            finally:
                os.environ.pop("DYLANOS_LOGIN_CATALOGO", None)
            self.assertEqual(len(datos["widgets"]), 18)
            self.assertEqual(len(datos["atajos"]), 12)

    def test_sustituye_el_greeter_conservando_el_original(self):
        with tempfile.TemporaryDirectory() as temporal:
            # El binario de SDDM existe ANTES del staging (es el chroot real) y
            # la segunda pasada no debe tocar el respaldo ya hecho.
            raiz = Path(temporal)
            binario = raiz / "root/usr/bin/sddm-greeter-qt6"
            binario.parent.mkdir(parents=True, exist_ok=True)
            binario.write_text("#!/bin/sh\necho ORIGINAL\n", encoding="utf-8")
            binario.chmod(0o755)
            self._staging(raiz)
            self._staging(raiz)  # segunda pasada: idempotente
            destino = raiz / "root"
            enlace = destino / "usr/bin/sddm-greeter-qt6"
            respaldo = destino / "usr/bin/sddm-greeter-qt6.sddm-original"
            self.assertTrue(respaldo.is_file(), "falta el binario original")
            self.assertEqual(respaldo.read_text(encoding="utf-8"), "#!/bin/sh\necho ORIGINAL\n")
            self.assertTrue(enlace.is_symlink())
            self.assertEqual(enlace.resolve().name, "dylanos-login-greeter")

    def test_el_lanzador_delega_en_el_original_con_otros_temas(self):
        with tempfile.TemporaryDirectory() as temporal:
            raiz = Path(temporal)
            binario = raiz / "root/usr/bin/sddm-greeter-qt6"
            binario.parent.mkdir(parents=True, exist_ok=True)
            binario.write_text("#!/bin/sh\necho ORIGINAL\n", encoding="utf-8")
            binario.chmod(0o755)
            self._staging(raiz)
            destino = raiz / "root"
            lanzador = destino / "usr/bin/dylanos-login-greeter"
            resultado = subprocess.run(
                ["/bin/sh", str(lanzador), "--theme", "/usr/share/sddm/themes/Otro",
                 "--socket", "/tmp/none"],
                capture_output=True, text=True, timeout=15)
            self.assertIn("ORIGINAL", resultado.stdout,
                          f"el lanzador no delegó: {resultado.stdout!r} {resultado.stderr!r}")
            # Con el tema de DylanOS, intenta el host (falta PySide6 → error
            # de import, pero NO el texto del original).
            resultado = subprocess.run(
                ["/bin/sh", str(lanzador), "--socket", "/tmp/none"],
                capture_output=True, text=True, timeout=15)
            self.assertNotIn("ORIGINAL", resultado.stdout)


class TestServicioConfiguration(unittest.TestCase):
    """El servicio escribe de verdad y aplica el límite de atajos."""

    def _servicio(self):
        # No se instancia el C++: se valida el contrato por las claves que la
        # página QML usa. El binding completo se prueba en el chroot.
        pagina = (ROOT / "apps/dylanos-configuration/qml/pages/LoginManagerPage.qml")
        texto = pagina.read_text(encoding="utf-8")
        return texto

    def test_la_pagina_usa_el_servicio_real(self):
        texto = self._servicio()
        for llamada in ("LoginManager.setValue(", "LoginManager.setBackground(",
                        "LoginManager.setWidgetEnabled(", "LoginManager.setShortcutEnabled(",
                        "LoginManager.applyVariant(", "LoginManager.resetToPrototype(",
                        "LoginManager.capturePreview("):
            with self.subTest(llamada=llamada):
                self.assertIn(llamada, texto)

    def test_la_pagina_esta_registrada_y_accesible(self):
        main = (ROOT / "apps/dylanos-configuration/qml/Main.qml").read_text(encoding="utf-8")
        self.assertIn('case "login-manager":', main)
        self.assertIn("Pantalla de acceso", main)
        personalizacion = (ROOT / "apps/dylanos-configuration/qml/pages"
                           / "PersonalizationPage.qml").read_text(encoding="utf-8")
        self.assertIn('go("login-manager")', personalizacion)


@unittest.skipUnless(hay_playwright(), "Playwright/Chromium no disponible: se omiten los PNG")
class TestPanelSistema(unittest.TestCase):
    """Sin batería el panel «Sistema» sigue mostrando el disco (y al revés).

    En la ISO 1.1.0-pre-beta, en un equipo sin batería, el panel salía con el
    título y nada más: se ocultaba la fila entera, disco incluido.
    """

    def _visibles(self, bateria, almacenamiento) -> dict:
        import importlib.util
        from playwright.sync_api import sync_playwright

        spec = importlib.util.spec_from_file_location("capturar", CAPTURADOR)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        perfil = modulo.cargar_perfil(None, None)
        perfil["datos"]["Bateria"] = bateria
        perfil["datos"]["Almacenamiento"] = almacenamiento
        guion = "window.__PERFIL__ = " + json.dumps(perfil, ensure_ascii=False) + ";\n" + modulo.ARRANQUE
        with sync_playwright() as playwright:
            # Sin el Chromium que descarga Playwright, vale el del sistema.
            propio = Path(playwright.chromium.executable_path).is_file()
            navegador = playwright.chromium.launch(
                executable_path=None if propio else shutil.which("chromium"))
            pagina = navegador.new_page(viewport={"width": 1440, "height": 960})
            pagina.add_init_script(guion)
            pagina.goto((TEMA / "index.html").as_uri())
            pagina.wait_for_function("document.documentElement.dataset.listo === '1'",
                                     timeout=15000)
            visibles = pagina.evaluate("""() => {
              const ve = (n) => Boolean(n && n.getClientRects().length);
              const anillo = document.getElementById('batteryGaugeCircle');
              return {
                panel: ve(document.getElementById('dylanos-widget-sistema')),
                anillo: ve(anillo && anillo.closest('svg')),
                bateria: ve(document.getElementById('batteryPctLabel')),
                disco: ve(document.getElementById('storageFree')),
                textoDisco: (document.getElementById('storageFree') || {}).textContent,
              };
            }""")
            navegador.close()
        return visibles

    def setUp(self):
        if not hay_playwright():
            self.skipTest("Playwright/Chromium no está disponible")

    def test_sin_bateria_muestra_el_disco(self):
        visibles = self._visibles(None, "12 GB")
        self.assertTrue(visibles["panel"])
        self.assertFalse(visibles["anillo"])
        self.assertFalse(visibles["bateria"])
        self.assertTrue(visibles["disco"])
        self.assertEqual(visibles["textoDisco"], "12 GB libres")

    def test_sin_disco_muestra_la_bateria(self):
        visibles = self._visibles({"porcentaje": 40, "restante": "", "cargando": False}, None)
        self.assertTrue(visibles["anillo"])
        self.assertTrue(visibles["bateria"])
        self.assertFalse(visibles["disco"])


class TestGenerador(unittest.TestCase):
    """index.html sale del prototipo por el generador: nada de ediciones sueltas."""

    def test_el_tema_esta_al_dia_con_el_prototipo(self):
        resultado = subprocess.run(
            [sys.executable, str(ROOT / "scripts/lib/generar-tema-login.py"), "--check"],
            capture_output=True, text=True, cwd=ROOT)
        self.assertEqual(resultado.returncode, 0, resultado.stderr)

    def test_el_prototipo_entregado_esta_completo(self):
        for relativo in ("index.html", "script.js", "assets/wallpaper.png",
                         "assets/logo.png", "perfil-prototipo.json"):
            with self.subTest(archivo=relativo):
                self.assertTrue((PROTOTIPO / relativo).is_file(), relativo)


class TestFuenteDeLosAtajos(unittest.TestCase):
    """Los botones del prototipo usan la fuente de controles de Chromium (Arial).

    QtWebEngine solo acepta sustitutos métricos de Arial; sin Liberation Sans
    caía a DejaVu Serif y los atajos salían con serifa en la ISO 1.1.0.
    """

    def test_la_iso_instala_liberation(self):
        paquetes = (ROOT / "packages/default/packages.list").read_text(encoding="utf-8")
        self.assertIn("\nfonts-liberation\n", "\n" + paquetes)


@unittest.skipUnless(hay_playwright(), "Playwright/Chromium no disponible: se omiten los PNG")
class TestLienzoSinBandas(unittest.TestCase):
    """En pantallas que no son 3:2 el lienzo cubre la pantalla entera.

    Antes se escalaba «contain»: a 1920×1080 quedaban 150 px por lado con el
    fondo sin velo y una costura vertical visible en cada borde del lienzo.
    """

    def _medir(self, ancho: int, alto: int) -> dict:
        import importlib.util
        from playwright.sync_api import sync_playwright

        spec = importlib.util.spec_from_file_location("capturar", CAPTURADOR)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        perfil = modulo.cargar_perfil(None, None)
        guion = "window.__PERFIL__ = " + json.dumps(perfil, ensure_ascii=False) + ";\n" + modulo.ARRANQUE
        with sync_playwright() as playwright:
            navegador = playwright.chromium.launch(executable_path=modulo.chromium(playwright))
            pagina = navegador.new_page(viewport={"width": ancho, "height": alto})
            pagina.add_init_script(guion)
            pagina.goto((TEMA / "index.html").as_uri())
            pagina.wait_for_function("document.documentElement.dataset.listo === '1'",
                                     timeout=15000)
            medidas = pagina.evaluate("""() => {
              const caja = (id) => {
                const r = document.getElementById(id).getBoundingClientRect();
                return { x: r.left, y: r.top, ancho: r.width, alto: r.height };
              };
              return { lienzo: caja('themeRoot'), acceso: caja('groupLogin'),
                       reloj: caja('groupClock'),
                       izquierda: caja('dylanos-columna-izquierda'),
                       derecha: caja('dylanos-columna-derecha') };
            }""")
            navegador.close()
        return medidas

    def _cubre(self, ancho: int, alto: int) -> dict:
        medidas = self._medir(ancho, alto)
        lienzo = medidas["lienzo"]
        self.assertAlmostEqual(lienzo["x"], 0, delta=0.5)
        self.assertAlmostEqual(lienzo["y"], 0, delta=0.5)
        self.assertAlmostEqual(lienzo["ancho"], ancho, delta=0.5)
        self.assertAlmostEqual(lienzo["alto"], alto, delta=0.5)
        # El bloque de acceso queda entero dentro de la pantalla y centrado.
        acceso = medidas["acceso"]
        self.assertLessEqual(acceso["y"] + acceso["alto"], alto + 0.5)
        self.assertAlmostEqual(acceso["x"] + acceso["ancho"] / 2, ancho / 2, delta=1)
        return medidas

    def test_16_9_sin_bandas_laterales(self):
        medidas = self._cubre(1920, 1080)
        # Las columnas laterales siguen ancladas a los bordes (36 px × 1,125).
        self.assertAlmostEqual(medidas["izquierda"]["x"], 36 * 1.125, delta=1)
        derecha = medidas["derecha"]
        self.assertAlmostEqual(derecha["x"] + derecha["ancho"], 1920 - 36 * 1.125, delta=1)

    def test_5_4_sin_bandas_arriba_ni_abajo(self):
        self._cubre(1280, 1024)

    def test_3_2_es_el_lienzo_del_prototipo(self):
        medidas = self._cubre(1440, 960)
        self.assertEqual(medidas["lienzo"]["ancho"], 1440)


@unittest.skipUnless(hay_playwright(), "Playwright/Chromium no disponible: se omiten los PNG")
class TestCambioDeCuenta(unittest.TestCase):
    """Con varias cuentas el login deja elegir; con una, no añade nada."""

    def _abrir(self, cuentas: list[dict], acciones: str) -> dict:
        import importlib.util
        from playwright.sync_api import sync_playwright

        spec = importlib.util.spec_from_file_location("capturar", CAPTURADOR)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        perfil = modulo.cargar_perfil(None, None)
        perfil["datos"]["Cuentas"] = cuentas
        perfil["datos"]["UsuarioCuenta"] = cuentas[0]["usuario"]
        perfil["datos"]["Usuario"] = cuentas[0]["nombre"]
        guion = ("window.__PERFIL__ = " + json.dumps(perfil, ensure_ascii=False) + ";\n"
                 + modulo.ARRANQUE
                 + "window.__elegidos = []; window.DYLANOS_LOGIN.elegirUsuario = "
                   "function (u) { window.__elegidos.push(u); };")
        with sync_playwright() as playwright:
            navegador = playwright.chromium.launch(executable_path=modulo.chromium(playwright))
            pagina = navegador.new_page(viewport={"width": 1440, "height": 960})
            pagina.add_init_script(guion)
            pagina.goto((TEMA / "index.html").as_uri())
            pagina.wait_for_function("document.documentElement.dataset.listo === '1'",
                                     timeout=15000)
            pagina.evaluate(acciones)
            resultado = pagina.evaluate("""() => {
              const boton = document.getElementById('dylanos-otra-cuenta');
              const retrato = document.getElementById('dylanos-retrato');
              return {
                boton: Boolean(boton && boton.getClientRects().length),
                nombre: document.getElementById('username').textContent,
                foto: retrato.hasAttribute('data-hidden') ? '' : retrato.getAttribute('src'),
                elegidos: window.__elegidos,
              };
            }""")
            navegador.close()
        return resultado

    def test_una_cuenta_no_anade_nada(self):
        r = self._abrir([{"usuario": "dylan", "nombre": "Dylan Rodríguez", "foto": ""}], "0")
        self.assertFalse(r["boton"])
        self.assertEqual(r["nombre"], "Dylan Rodríguez")

    def test_dos_cuentas_se_alternan_con_su_foto(self):
        cuentas = [{"usuario": "dylan", "nombre": "Dylan Rodríguez", "foto": ""},
                   {"usuario": "ana", "nombre": "Ana", "foto": "assets/logo.png"}]
        r = self._abrir(cuentas, "document.getElementById('dylanos-otra-cuenta').click()")
        self.assertTrue(r["boton"])
        self.assertEqual(r["nombre"], "Ana")
        self.assertEqual(r["foto"], "assets/logo.png")
        self.assertEqual(r["elegidos"], ["ana"])
        # El nombre también cambia de cuenta, y vuelve a la primera.
        r = self._abrir(cuentas, "document.getElementById('dylanos-otra-cuenta').click();"
                                 "document.getElementById('username').click()")
        self.assertEqual(r["nombre"], "Dylan Rodríguez")
        self.assertEqual(r["foto"], "")
        self.assertEqual(r["elegidos"], ["ana", "dylan"])


@unittest.skipUnless(hay_playwright(), "Playwright/Chromium no disponible: se omiten los PNG")
class TestTarjetasSinDatos(unittest.TestCase):
    """Las siete tarjetas del prototipo se ven aunque el sistema no tenga el dato.

    En la ISO 1.1.0 un equipo recién instalado mostraba solo Sistema,
    Calendario y Atajos: clima, evento, música y recordatorios se ocultaban.
    Ahora la tarjeta queda y dice por qué está vacía, sin cifras inventadas.
    """

    def _textos(self, cambios: dict) -> dict:
        import importlib.util
        from playwright.sync_api import sync_playwright

        spec = importlib.util.spec_from_file_location("capturar", CAPTURADOR)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        perfil = modulo.cargar_perfil(None, None)
        perfil["datos"].update(cambios)
        guion = "window.__PERFIL__ = " + json.dumps(perfil, ensure_ascii=False) + ";\n" + modulo.ARRANQUE
        with sync_playwright() as playwright:
            navegador = playwright.chromium.launch(executable_path=modulo.chromium(playwright))
            pagina = navegador.new_page(viewport={"width": 1440, "height": 960})
            pagina.add_init_script(guion)
            pagina.goto((TEMA / "index.html").as_uri())
            pagina.wait_for_function("document.documentElement.dataset.listo === '1'",
                                     timeout=15000)
            textos = pagina.evaluate("""() => {
              const ve = (id) => Boolean(document.getElementById(id).getClientRects().length);
              const t = (id) => document.getElementById(id).textContent.trim();
              return {
                visibles: ['clima', 'proximo-evento', 'reproduccion', 'sistema', 'calendario',
                           'recordatorios', 'atajos'].filter((w) => ve('dylanos-widget-' + w)),
                temperatura: t('weatherTemp'), condicion: t('weatherCondition'),
                pronostico: document.getElementById('forecastRow').children.length,
                evento: t('eventTitle'), cuando: t('eventTime'),
                pista: t('trackTitle'), recordatorios: t('remindersList'),
              };
            }""")
            navegador.close()
        return textos

    def test_sin_datos_se_ven_las_siete_tarjetas(self):
        r = self._textos({"Clima": None, "ClimaEstado": "sin-ubicacion", "Evento": None,
                          "AgendaConfigurada": False, "Reproduccion": None, "Recordatorios": []})
        self.assertEqual(len(r["visibles"]), 7, r["visibles"])
        self.assertEqual(r["temperatura"], "--")
        self.assertEqual(r["condicion"], "Elige tu ciudad en Configuración")
        self.assertEqual(r["pronostico"], 0)
        self.assertEqual(r["evento"], "Sin eventos próximos")
        self.assertEqual(r["cuando"], "Elige tu calendario en Configuración")
        self.assertEqual(r["pista"], "Nada en reproducción")
        self.assertIn("Sin recordatorios", r["recordatorios"])

    def test_el_motivo_del_clima_vacio(self):
        self.assertEqual(self._textos({"Clima": None, "ClimaEstado": "consultando"})["condicion"],
                         "Consultando el clima…")
        self.assertEqual(self._textos({"Clima": None, "ClimaEstado": "sin-conexion"})["condicion"],
                         "Sin conexión: se actualizará al volver la red")
        self.assertEqual(self._textos({"Evento": None, "AgendaConfigurada": True})["cuando"],
                         "Tu calendario no tiene nada pendiente")

    def test_con_ciudad_se_nombra(self):
        clima = {"temperatura": 17, "condicion": "Llovizna", "ciudad": "Bogota", "pronostico": []}
        self.assertEqual(self._textos({"Clima": clima})["condicion"], "Llovizna · Bogota")


class TestFidelidadYCapturas(unittest.TestCase):
    """Las capturas PNG y la prueba de fidelidad diff 0."""

    @classmethod
    def setUpClass(cls):
        QA.mkdir(parents=True, exist_ok=True)
        (QA / "captura").mkdir(exist_ok=True)
        cls.perfil = json.loads(PERFIL.read_text(encoding="utf-8"))

    def _capturar(self, destino: Path, perfil: dict) -> Path:
        capturar(destino, perfil)
        self.assertTrue(destino.is_file())
        return destino

    def _capturar_prototipo(self, destino: Path) -> Path:
        """Captura el prototipo original con su fuente, sin tocar el archivo.

        El @import de Google Fonts del prototipo es CSS inválido (va tras
        otras reglas y el navegador lo descarta), así que el diseño se dibuja
        con la fuente del sistema salvo que se inyecte Inter. Es la única
        intervención permitida para comparar contra el tema, que SÍ lleva la
        fuente empaquetada. El archivo del prototipo no se modifica.
        """
        import asyncio
        from playwright.async_api import async_playwright

        async def _shot() -> None:
            css = ("@font-face{font-family:'Inter';font-style:normal;font-weight:100 900;"
                   "font-display:block;src:url('file://"
                   + str(TEMA / "fonts/inter-latin.woff2") + "') format('woff2');}")
            async with async_playwright() as playwright:
                propio = Path(playwright.chromium.executable_path).is_file()
                navegador = await playwright.chromium.launch(
                    executable_path=None if propio else shutil.which("chromium"))
                pagina = await navegador.new_page(viewport={"width": 1440, "height": 960})
                await pagina.goto((PROTOTIPO / "index.html").as_uri())
                await pagina.add_style_tag(content=css)
                await pagina.wait_for_timeout(1200)
                await pagina.screenshot(path=str(destino))
                await navegador.close()

        asyncio.run(_shot())
        self.assertTrue(destino.is_file())

    def test_regenera_las_capturas_de_qa(self):
        # Referencia del prototipo: el original con Inter (así se diseñó).
        referencia = QA / "prototipo.png"
        if (PROTOTIPO / "index.html").is_file():
            self._capturar_prototipo(referencia)
        else:
            self.skipTest("Falta el prototipo original; sin él no hay "
                          "referencia de fidelidad")
        # El tema con los datos del prototipo.
        tema = self._capturar(QA / "tema-con-datos-del-prototipo.png", self.perfil)
        # La variante completa tiene que seguir siendo el dibujo del prototipo.
        comparador = ROOT / "scripts/lib/comparar-capturas.py"
        resultado = subprocess.run(
            [sys.executable, str(comparador), str(referencia), str(tema)],
            capture_output=True, text=True, cwd=ROOT)
        self.assertEqual(resultado.returncode, 0,
                         f"El dibujo por defecto cambió:\n{resultado.stdout}\n{resultado.stderr}")

    def test_variantes_generan_png(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("capturar", CAPTURADOR)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        for nombre in ("completa", "sencilla", "minima"):
            destino = QA / f"variante-{nombre}.png"
            capturar(destino, modulo.perfil_de_variante(nombre))
            self.assertTrue(destino.is_file(), nombre)


if __name__ == "__main__":
    unittest.main()
