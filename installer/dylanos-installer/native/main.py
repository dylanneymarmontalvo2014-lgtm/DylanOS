#!/usr/bin/env python3
"""Instalador nativo de DylanOS.

El instalador es una aplicación de escritorio propia: una ventana Qt WebEngine
con su icono, título y entrada de escritorio que muestra la interfaz React del
instalador servida por el backend REST local. No se abre ningún navegador
externo (nada de Firefox ni xdg-open).

La ventana se abre en modo normal con la barra de título del sistema, que
aporta los botones de menú (minimizar, maximizar/ajustar tamaño y cerrar) y
permite redimensionar. La barra decorativa de la interfaz React se oculta
para no duplicar esos controles.

Uso:
    dylanos-installer              # ventana con botones de menú (medio live)
    dylanos-installer --fullscreen # pantalla completa tipo quiosco (opcional)
    dylanos-installer --smoke      # valida que la interfaz carga y sale (QA)
"""
import argparse
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import time

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "server.py"
PORT = 8088
URL = f"http://127.0.0.1:{PORT}"
AUTH_TOKEN = ""
# Ruta compartida con el backend (que puede ejecutarse como root) para poder
# cerrar la ventana cuando la interfaz pide reiniciar o salir.
# Usa XDG_RUNTIME_DIR para evitar ruta global predecible.
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
PID_FILE = RUNTIME_DIR / "dylanos-installer-gui.pid"


def port_open(port=PORT, host="127.0.0.1", timeout=0.4):
    """True si el backend ya está escuchando en el puerto indicado."""
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(timeout)
        return sock.connect_ex((host, port)) == 0


def launch_backend(port=PORT, timeout=25.0):
    """Arranca el backend y le entrega un secreto por un canal heredado."""
    if port_open(port):
        raise SystemExit("El backend del instalador ya está usando el puerto local.")
    if not BACKEND.is_file():
        raise SystemExit(f"Backend del instalador no encontrado: {BACKEND}")
    global AUTH_TOKEN
    token = secrets.token_urlsafe(32)
    AUTH_TOKEN = token
    if os.geteuid() == 0:
        command = ["/usr/bin/python3", str(BACKEND)]
    elif subprocess.run(["sudo", "-n", "true"], capture_output=True).returncode == 0:
        command = ["sudo", "-n", "/usr/bin/python3", str(BACKEND)]
    else:
        command = ["/usr/bin/python3", str(BACKEND)]
    process = subprocess.Popen(
        command,
        stdin=subprocess.PIPE,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    process.stdin.write((token + "\n").encode("ascii"))
    process.stdin.close()
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if port_open(port):
            return process
        if process.poll() is not None:
            raise SystemExit("El backend del instalador terminó de forma inesperada.")
        time.sleep(0.2)
    process.terminate()
    raise SystemExit("El backend del instalador no respondió a tiempo.")


def write_pid_file():
    """Registra el PID de la ventana para que el backend pueda cerrarla."""
    try:
        PID_FILE.parent.mkdir(parents=True, exist_ok=True)
        PID_FILE.write_text(f"{os.getpid()}\n", encoding="utf-8")
        # Permisos restrictivos: solo el usuario puede leer/escribir
        PID_FILE.chmod(0o600)
    except OSError:
        pass


def clear_pid_file():
    try:
        if PID_FILE.read_text(encoding="utf-8").strip() == str(os.getpid()):
            PID_FILE.unlink()
    except OSError:
        pass


def validate_pid_file(pid_file: Path) -> int | None:
    """Valida que el PID file corresponde a nuestro proceso del instalador.
    Retorna el PID si es válido, None si no."""
    try:
        pid_text = pid_file.read_text(encoding="utf-8").strip()
        if not pid_text.isdigit():
            return None
        pid = int(pid_text)
        if pid <= 1:
            return None
        # Validar que el proceso existe y es nuestro ejecutable
        exe_path = Path(f"/proc/{pid}/exe")
        if not exe_path.exists():
            return None
        # Resolver el ejecutable real (maneja symlinks)
        try:
            real_exe = exe_path.resolve()
            # Verificar que es python3 ejecutando nuestro backend o main
            if "python" not in real_exe.name:
                return None
        except (OSError, PermissionError):
            return None
        # Validar owner del proceso
        import pwd
        proc_owner = pwd.getpwuid(os.stat(f"/proc/{pid}").st_uid).pw_uid
        if proc_owner != os.getuid():
            return None
        return pid
    except (OSError, ValueError, KeyError):
        return None


def main():
    parser = argparse.ArgumentParser(description="Instalador nativo de DylanOS")
    parser.add_argument("--url", default=URL, help=f"Interfaz a mostrar (por defecto {URL})")
    parser.add_argument("--windowed", action="store_true", help="Ventana normal (ya es el comportamiento por defecto)")
    parser.add_argument("--fullscreen", action="store_true", help="Pantalla completa tipo quiosco (oculta los botones de menú del sistema)")
    parser.add_argument("--width", type=int, default=1180)
    parser.add_argument("--height", type=int, default=780)
    parser.add_argument("--smoke", action="store_true", help="Comprueba que la interfaz carga y sale (QA)")
    parser.add_argument("--screenshot", type=Path, help="Guarda una captura de la ventana (QA)")
    parser.add_argument("--timeout", type=float, default=45.0, help="Espera máxima de la interfaz (QA)")
    args = parser.parse_args()

    backend_process = launch_backend()
    write_pid_file()

    from PySide6.QtCore import QTimer, Qt, QUrl
    from PySide6.QtGui import QIcon
    from PySide6.QtWebEngineCore import QWebEngineSettings, QWebEngineUrlRequestInterceptor
    from PySide6.QtWebEngineWidgets import QWebEngineView
    from PySide6.QtWidgets import QApplication

    # Qt WebEngine necesita contextos OpenGL compartidos antes de crear la app.
    QApplication.setAttribute(Qt.ApplicationAttribute.AA_ShareOpenGLContexts)
    app = QApplication(sys.argv)
    app.setOrganizationName("DylanOS")
    app.setApplicationName("dylanos-installer")
    app.setApplicationDisplayName("Instalar DylanOS")
    app.setDesktopFileName("dylanos-installer")
    icon = QIcon.fromTheme("distributor-logo-dylanos")
    app.setWindowIcon(icon)

    class InstallerAuthorizationInterceptor(QWebEngineUrlRequestInterceptor):
        """Añade el secreto de sesión solo a las peticiones del backend local."""

        def interceptRequest(self, info):
            request_url = info.requestUrl()
            if request_url.host() in ("127.0.0.1", "localhost"):
                info.setHttpHeader(b"Authorization", f"Bearer {AUTH_TOKEN}".encode("ascii"))

    class InstallerView(QWebEngineView):
        """Ventana del instalador; Esc abandona la pantalla completa."""

        def keyPressEvent(self, event):
            if event.key() == Qt.Key.Key_Escape and self.isFullScreen():
                self.showNormal()
                return
            super().keyPressEvent(event)

        def closeEvent(self, event):
            super().closeEvent(event)
            app.quit()

    view = InstallerView()
    authorization_interceptor = InstallerAuthorizationInterceptor()
    view.page().profile().setUrlRequestInterceptor(authorization_interceptor)
    view.setWindowTitle("Instalar DylanOS")
    view.setWindowIcon(icon)
    view.setMinimumSize(900, 600)
    view.resize(args.width, args.height)

    settings = view.page().settings()
    settings.setAttribute(QWebEngineSettings.WebAttribute.ScrollAnimatorEnabled, True)
    settings.setAttribute(QWebEngineSettings.WebAttribute.LocalContentCanAccessRemoteUrls, False)
    # Sin menú contextual del navegador: la ventana es una app de escritorio.
    view.setContextMenuPolicy(Qt.ContextMenuPolicy.NoContextMenu)

    def fail(code, message):
        print(message, file=sys.stderr, flush=True)
        clear_pid_file()
        app.exit(code)

    def quit_now(*_):
        app.quit()

    import signal
    signal.signal(signal.SIGTERM, lambda *_: QTimer.singleShot(0, quit_now))
    signal.signal(signal.SIGINT, lambda *_: QTimer.singleShot(0, quit_now))

    if args.smoke or args.screenshot:
        def validate(ok):
            if not ok:
                fail(4, "El instalador no pudo cargar la interfaz en la ventana nativa.")
                return

            def finish(components):
                count = int(components or 0)
                if count <= 0:
                    fail(5, "La interfaz del instalador está vacía.")
                    return

                def done():
                    print(f"Instalador nativo OK: ventana Qt WebEngine con {count} componentes en pantalla.")
                    clear_pid_file()
                    app.exit(0)

                if args.screenshot:
                    def grab():
                        args.screenshot.parent.mkdir(parents=True, exist_ok=True)
                        if not view.grab().save(str(args.screenshot)):
                            fail(2, "No se pudo guardar la captura de la ventana.")
                            return
                        done()

                    # Espera a que el compositor pinte la interfaz antes de capturar.
                    QTimer.singleShot(1500, grab)
                    return
                done()

            view.page().runJavaScript(
                "document.querySelector('#root') ? document.querySelector('#root').children.length : 0",
                finish,
            )

        view.loadFinished.connect(validate)
        QTimer.singleShot(int(args.timeout * 1000), lambda: fail(6, "Tiempo de espera agotado al cargar el instalador."))

    # La interfaz React dibuja en su parte superior una barra decorativa con
    # botones de ventana falsos; la ventana nativa ya tiene minimizar,
    # maximizar/ajustar tamaño y cerrar en su barra de título, así que se
    # oculta esa barra para no duplicar controles.
    def hide_decoration_buttons(ok):
        if not ok:
            return
        view.page().runJavaScript(
            "(function(){var bar=document.querySelector('#root > div > div');"
            "if(bar&&bar.querySelector('button[title=\"Cerrar\"]')){bar.style.display='none';}})();"
        )

    view.loadFinished.connect(hide_decoration_buttons)
    view.load(QUrl(args.url))
    view.show()
    # Ventana normal por defecto: la barra de título del sistema aporta los
    # botones de menú (minimizar, maximizar y cerrar) y permite redimensionar.
    # --fullscreen es opcional, solo para modo quiosco.
    if args.fullscreen:
        view.showFullScreen()

    result = app.exec()
    clear_pid_file()
    if backend_process is not None and backend_process.poll() is None:
        backend_process.terminate()
        try:
            backend_process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            backend_process.kill()
    del view
    return result


if __name__ == "__main__":
    sys.exit(main())
