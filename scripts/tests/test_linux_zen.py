import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "scripts/lib/linux-zen.sh"


class LinuxZenTest(unittest.TestCase):
    def run_helper(self, root):
        return subprocess.run(
            ["bash", "-c", 'source "$1"; dylanos_select_zen_kernel "$2"', "_", str(HELPER), str(root)],
            capture_output=True, text=True,
        )

    def test_exact_zen_selected_not_debian(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "boot").mkdir()
            (root / "lib/modules/7.3.10-zen1").mkdir(parents=True)
            for name in ("vmlinuz-7.3.10-zen1", "initrd.img-7.3.10-zen1", "vmlinuz-9.0-amd64"):
                (root / "boot" / name).write_bytes(b"fixture")
            result = self.run_helper(root)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), "vmlinuz-7.3.10-zen1")

    def test_incomplete_zen_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "boot").mkdir()
            (root / "boot/vmlinuz-7.3.10-zen1").write_bytes(b"fixture")
            result = self.run_helper(root)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Falta el kernel Linux Zen", result.stderr)

    def test_entry_points_use_zen(self):
        build = (ROOT / "scripts/build.sh").read_text()
        iso = (ROOT / "scripts/iso.sh").read_text()
        self.assertIn("scripts/lib/build-linux-zen.sh", build)
        self.assertIn('dylanos_select_zen_kernel "$CHROOT"', build)
        self.assertIn('KERNEL_FLAVOR="${DYLANOS_KERNEL:-zen}"', build)
        self.assertIn('KERNEL="$(dylanos_select_kernel "$CHROOT" "$KERNEL_FLAVOR")"', iso)
        self.assertIn('dylanos_kernel_flavor "${DYLANOS_KERNEL:-zen}"', iso)
        self.assertLess(iso.index('dylanos_select_kernel "$CHROOT"'), iso.index("mksquashfs \"$CHROOT"))

    def run_select(self, root, flavor):
        return subprocess.run(
            ["bash", "-c", 'source "$1"; dylanos_select_kernel "$2" "$3"', "_", str(HELPER), str(root), flavor],
            capture_output=True, text=True,
        )

    def test_debian_flavor_selects_newest_debian_kernel(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "boot").mkdir()
            for release in ("6.12.9+deb13-amd64", "6.12.122+deb13-amd64"):
                (root / "lib/modules" / release).mkdir(parents=True)
                for name in ("vmlinuz-", "initrd.img-"):
                    (root / "boot" / (name + release)).write_bytes(b"fixture")
            result = self.run_select(root, "debian")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), "vmlinuz-6.12.122+deb13-amd64")

    def test_unknown_flavor_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            result = self.run_select(Path(temp), "liquorix")
            self.assertEqual(result.returncode, 2)
            self.assertIn("DYLANOS_KERNEL", result.stderr)
