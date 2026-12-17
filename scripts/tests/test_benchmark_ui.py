"""Contratos de las sondas de sesión: sin pantalla no se inventan métricas."""
from __future__ import annotations

import os
from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
UI = ROOT / "scripts" / "benchmarks" / "ui_probe.py"
SESSION = ROOT / "scripts" / "benchmarks" / "session_benchmark.py"


class NoDisplayContractTests(unittest.TestCase):
    def env_without_display(self) -> dict[str, str]:
        env = dict(os.environ)
        env.pop("DISPLAY", None)
        env.pop("WAYLAND_DISPLAY", None)
        return env

    def test_ui_probe_refuses_without_a_graphical_session(self):
        completed = subprocess.run(
            [sys.executable, str(UI), "--seconds", "1"],
            capture_output=True, text=True, env=self.env_without_display())
        self.assertEqual(completed.returncode, 2)
        self.assertIn("sesión gráfica", completed.stderr)
        self.assertEqual(completed.stdout.strip(), "")

    def test_session_benchmark_refuses_without_a_graphical_session(self):
        completed = subprocess.run(
            [sys.executable, str(SESSION), "--skip-apps"],
            capture_output=True, text=True, env=self.env_without_display())
        self.assertEqual(completed.returncode, 2)
        self.assertIn("sesión gráfica", completed.stderr)

    def test_ui_probe_documents_its_usage(self):
        completed = subprocess.run([sys.executable, str(UI), "--help"],
                                   capture_output=True, text=True)
        self.assertEqual(completed.returncode, 0)
        self.assertIn("--seconds", completed.stdout)

    def test_session_benchmark_documents_its_usage(self):
        completed = subprocess.run([sys.executable, str(SESSION), "--help"],
                                   capture_output=True, text=True)
        self.assertEqual(completed.returncode, 0)
        self.assertIn("--idle-seconds", completed.stdout)


if __name__ == "__main__":
    unittest.main()
