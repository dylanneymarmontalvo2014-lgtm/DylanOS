import importlib.util
from pathlib import Path
import unittest

MODULE_PATH = Path(__file__).resolve().parents[1] / "benchmarks" / "session_benchmark.py"
SPEC = importlib.util.spec_from_file_location("session_benchmark", MODULE_PATH)
session = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(session)


def passing_report():
    system_metrics = (
        "ram_used_max", "cpu_average", "cpu_max", "gpu",
        "disk_read_average", "disk_write_average", "ui_response", "frame_pacing",
    )
    app_metrics = ("ram_rss_max", "cpu_average", "cpu_max", "gpu")
    return {
        "idle": {"budget": {"checks": {
            **{name: {"status": "pass"} for name in system_metrics},
            "swap": {"status": "warning"},
        }}},
        "apps": {"apps": {
            name: {"report": {"budget": {"checks": {
                metric: {"status": "pass"} for metric in app_metrics
            }}}}
            for name in ("calculator", "browser")
        }},
    }


class StrictGateTests(unittest.TestCase):
    def test_strict_gate_allows_ideal_swap_warning(self):
        self.assertEqual(
            session.strict_failures(passing_report(), {"calculator", "browser"}),
            [],
        )

    def test_strict_gate_fails_missing_metrics_and_applications(self):
        report = passing_report()
        del report["idle"]["budget"]["checks"]["gpu"]
        report["apps"]["apps"]["browser"]["report"]["budget"]["checks"]["gpu"] = {
            "status": "unknown",
        }
        failures = session.strict_failures(report, {"calculator", "browser", "console"})
        self.assertIn("sistema en reposo: gpu=unknown", failures)
        self.assertIn("aplicación browser: gpu=unknown", failures)
        self.assertIn("aplicación console: sin informe", failures)


if __name__ == "__main__":
    unittest.main()
