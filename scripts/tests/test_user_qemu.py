"""Contrato de scripts/user_QEMU.sh: VM persistente con usuario propio.

Comprueba lo que no necesita root ni QEMU en ejecución: sintaxis del script,
parámetros declarados (100 GB, cuenta DylanOS_user, foto de perfil), el
contrato JSON que recibe el instalador oficial y el sufijo de partición de NBD,
que es el dispositivo con el que el script instala desde el anfitrión.
"""

import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "user_QEMU.sh"
BACKEND = ROOT / "installer" / "dylanos-installer" / "backend"


class UserQemuContractTest(unittest.TestCase):
    def setUp(self):
        self.assertTrue(SCRIPT.is_file(), f"Falta {SCRIPT}")
        self.source = SCRIPT.read_text(encoding="utf-8")

    def test_sintaxis_bash(self):
        subprocess.run(["bash", "-n", str(SCRIPT)], check=True)
        self.assertTrue(SCRIPT.stat().st_mode & 0o111, "user_QEMU.sh debe ser ejecutable")
        self.assertIn("--install-only", self.source)

    def test_herramientas_de_sistema_en_path(self):
        # parted/mkfs.* viven en sbin y el PATH de la sesión no siempre lo trae.
        self.assertIn('export PATH="/usr/sbin:/sbin', self.source)

    def test_disco_persistente_de_100_gb(self):
        self.assertIn('DISK_SIZE="100G"', self.source)
        self.assertIn("dylanos-user-100g.qcow2", self.source)
        # Un arranque posterior reutiliza el disco: nunca se recrea solo.
        self.assertIn('if [[ -f "$VM_DISK" && -f "$INSTALL_MARKER" ]]', self.source)

    def test_cuenta_y_foto(self):
        self.assertIn('VM_USERNAME="dylanos_user"', self.source)
        self.assertIn('VM_FULLNAME="DylanOS_user"', self.source)
        self.assertIn('DYLANOS_VM_PASSWORD:-DylanOS26', self.source)
        self.assertIn('AVATAR="$ROOT/branding/logo.png"', self.source)
        self.assertIn('"$home/.face"', self.source)
        # Publicada para el login (corre como sddm y no puede leer /home):
        # icono de AccountsService (tema SDDM QML) y carpeta del helper HTML.
        self.assertIn("var/lib/AccountsService/icons", self.source)
        self.assertIn("login-manager/fotos", self.source)
        self.assertTrue((ROOT / "branding" / "logo.png").is_file())

    def test_instala_con_el_instalador_oficial(self):
        # Sin duplicar el instalador: se ejecuta perform_installation del
        # backend real dentro de un namespace de montaje privado.
        self.assertIn("perform_installation", self.source)
        self.assertIn("--propagation private", self.source)
        self.assertIn("/run/live/medium", self.source)
        self.assertIn("sys/firmware/efi", self.source)

    def test_config_del_instalador(self):
        match = re.search(
            r"DYLANOS_VM_PASSWORD=\"\$VM_PASSWORD\" python3 - .*?<<'PY'\n(.*?)\nPY\n",
            self.source,
            re.S,
        )
        self.assertIsNotNone(match, "No se encontró el generador de configuración JSON")
        snippet = match.group(1)

        with tempfile.NamedTemporaryFile(suffix=".json", delete=False) as handle:
            config_path = handle.name
        subprocess.run(
            [
                sys.executable,
                "-",
                config_path,
                "/dev/nbd0",
                "dylanos_user",
                "DylanOS_user",
                "dylanos-user",
                "es_419",
                "Español (Latinoamérica)",
            ],
            input=snippet,
            text=True,
            check=True,
            env={"DYLANOS_VM_PASSWORD": "dylanos", "PATH": "/usr/bin:/bin"},
        )
        config = json.loads(Path(config_path).read_text(encoding="utf-8"))
        Path(config_path).unlink()

        self.assertEqual(config["disk"], "/dev/nbd0")
        self.assertEqual(config["mode"], "auto")
        self.assertEqual(config["language"], "es_419")
        self.assertEqual(config["user"]["username"], "dylanos_user")
        self.assertEqual(config["user"]["fullName"], "DylanOS_user")
        self.assertEqual(config["user"]["hostname"], "dylanos-user")
        self.assertTrue(config["user"]["password"])

    def test_particiones_nbd_usan_sufijo_p(self):
        sys.path.insert(0, str(BACKEND))
        try:
            import server
        finally:
            sys.path.remove(str(BACKEND))
        # Instalar desde el anfitrión expone el disco como /dev/nbd0: sus
        # particiones son nbd0p1/nbd0p3, no nbd01/nbd03.
        self.assertEqual(server._device_suffix("/dev/nbd0"), "p")
        self.assertEqual(server._device_suffix("/dev/nvme0n1"), "p")
        self.assertEqual(server._device_suffix("/dev/mmcblk0"), "p")
        self.assertEqual(server._device_suffix("/dev/sda"), "")

    def test_dialogo_de_disco_sin_marca(self):
        # Un disco sin marca de instalación nunca se borra sin preguntar.
        self.assertIn("no consta una instalación completada", self.source)
        self.assertIn("--reset", self.source)


if __name__ == "__main__":
    unittest.main()
