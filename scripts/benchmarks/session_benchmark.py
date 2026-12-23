#!/usr/bin/env python3
"""Mide la sesión completa en una máquina real: reposo, interfaz y apps.

Encadena las tres piezas que ya existen para que una sola orden produzca el
informe que pide la especificación de recursos:

1. `ui_probe.py` dentro de la sesión gráfica → FPS, frame pacing y latencias.
2. `resource_benchmark.py --mode system` con esa sonda → RAM/CPU/GPU/swap/disco
   del sistema en reposo, sin apps de usuario.
3. `app_budgets.py` sin `--offscreen` → presupuesto de cada app oficial.

No inventa métricas: si algo no se puede medir, el informe lo deja como
«no disponible» con su motivo.

Uso (dentro de la sesión, sin apps abiertas):
    python3 scripts/benchmarks/session_benchmark.py --output-dir benchmark-results/session
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess
import sys
import time

BENCHMARKS = Path(__file__).resolve().parent
RESOURCE = BENCHMARKS / "resource_benchmark.py"
UI = BENCHMARKS / "ui_probe.py"
APPS = BENCHMARKS / "app_budgets.py"


def _run(command: list[str], **kwargs) -> subprocess.CompletedProcess:
    return subprocess.run(command, capture_output=True, text=True, **kwargs)


def strict_failures(report: dict, expected_apps: set[str]) -> list[str]:
    """Devuelve métricas ausentes, fuera de límite o aplicaciones no medidas."""
    failures: list[str] = []
    idle = report.get("idle", {})
    idle_checks = idle.get("budget", {}).get("checks", {})
    required_idle = (
        "ram_used_max", "cpu_average", "cpu_max", "gpu",
        "disk_read_average", "disk_write_average", "ui_response", "frame_pacing",
    )
    for metric in required_idle:
        status = idle_checks.get(metric, {}).get("status", "unknown")
        if status != "pass":
            failures.append(f"sistema en reposo: {metric}={status}")
    swap_status = idle_checks.get("swap", {}).get("status", "unknown")
    if swap_status not in ("pass", "warning"):
        failures.append(f"sistema en reposo: swap={swap_status}")

    measured_apps = report.get("apps", {}).get("apps", {})
    for name in sorted(expected_apps - measured_apps.keys()):
        failures.append(f"aplicación {name}: sin informe")
    for name in sorted(expected_apps & measured_apps.keys()):
        entry = measured_apps[name]
        app_report = entry.get("report")
        if app_report is None:
            failures.append(f"aplicación {name}: {entry.get('error', 'sin informe')}")
            continue
        checks = app_report.get("budget", {}).get("checks", {})
        for metric in ("ram_rss_max", "cpu_average", "cpu_max", "gpu"):
            status = checks.get(metric, {}).get("status", "unknown")
            if status != "pass":
                failures.append(f"aplicación {name}: {metric}={status}")
    return failures


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=Path("benchmark-results/session"))
    parser.add_argument("--idle-seconds", type=float, default=60.0)
    parser.add_argument("--settle-seconds", type=float, default=20.0,
                        help="espera antes de medir para que el escritorio se asiente")
    parser.add_argument("--ui-seconds", type=float, default=20.0)
    parser.add_argument("--app-seconds", type=float, default=15.0)
    parser.add_argument("--skip-apps", action="store_true")
    parser.add_argument("--skip-ui", action="store_true")
    parser.add_argument("--strict", action="store_true",
                        help="falla ante límites excedidos o métricas requeridas ausentes")
    args = parser.parse_args(argv)

    if not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
        print("session_benchmark: ejecútalo dentro de la sesión gráfica", file=sys.stderr)
        return 2
    if args.settle_seconds < 0:
        parser.error("--settle-seconds no puede ser negativo")

    args.output_dir.mkdir(parents=True, exist_ok=True)
    report: dict = {
        "date_utc": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC"),
        "display": os.environ.get("DISPLAY"),
        "wayland": os.environ.get("WAYLAND_DISPLAY"),
    }

    if not args.skip_ui:
        ui_json = args.output_dir / "ui-probe.json"
        completed = _run([sys.executable, str(UI), "--seconds", str(args.ui_seconds),
                          "--json", str(ui_json)])
        if ui_json.is_file():
            report["ui_probe"] = json.loads(ui_json.read_text(encoding="utf-8"))
        else:
            report["ui_probe_error"] = (completed.stderr or completed.stdout).strip()

    if args.settle_seconds:
        print(f"Esperando {args.settle_seconds:g} s antes de medir el reposo…", flush=True)
        time.sleep(args.settle_seconds)

    idle_json = args.output_dir / "idle.json"
    idle_command = [sys.executable, str(RESOURCE), "--name", "system", "--mode", "system",
                    "--duration", str(args.idle_seconds), "--warmup", "5",
                    "--output", str(idle_json)]
    if (args.output_dir / "ui-probe.json").is_file():
        idle_command += ["--ui-json", str(args.output_dir / "ui-probe.json")]
    idle = _run(idle_command)
    if idle_json.is_file():
        report["idle"] = json.loads(idle_json.read_text(encoding="utf-8"))
    else:
        report["idle_error"] = (idle.stderr or idle.stdout).strip()

    if not args.skip_apps:
        apps_dir = args.output_dir / "apps"
        apps_json = apps_dir / "apps-budget.json"
        apps = _run([sys.executable, str(APPS), "--duration", str(args.app_seconds),
                     "--warmup", "6", "--output-dir", str(apps_dir)])
        if apps_json.is_file():
            report["apps"] = json.loads(apps_json.read_text(encoding="utf-8"))
        else:
            report["apps_error"] = (apps.stderr or apps.stdout).strip()

    (args.output_dir / "session-budget.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    lines = ["# Presupuesto de recursos de la sesión", "",
             f"- Fecha UTC: `{report['date_utc']}`",
             f"- Sesión: `{report.get('display') or report.get('wayland')}`", ""]
    if "idle" in report:
        budget = report["idle"]["budget"]
        lines += [f"## Sistema en reposo — estado **{budget['status']}**", "",
                  "| Contrato | Estado | Valor | Límite |", "|---|---|---:|---:|"]
        for name, check in budget["checks"].items():
            value = check.get("value")
            lines.append(f"| `{name}` | {check['status']} | "
                         f"{'—' if value is None else value} | {check.get('limit', '—')} |")
        lines.append("")
    if "ui_probe" in report:
        probe = report["ui_probe"]
        lines += ["## Interfaz", "",
                  f"- FPS medios: {probe.get('fps_avg')} "
                  f"(p95 de fotograma {probe.get('frame_ms', {}).get('p95')} ms, "
                  f"{probe.get('jank_percent')} % de fotogramas perdidos)",
                  f"- Presentación p95: {probe.get('present_latency_ms', {}).get('p95')} ms",
                  f"- Bucle de eventos p95: {probe.get('event_loop_latency_ms', {}).get('p95')} ms", ""]
    if "apps" in report:
        entries = report["apps"].get("apps", {})
        lines += ["## Aplicaciones oficiales", "",
                  "| App | RAM PSS máx (MiB) | CPU media | Estado |", "|---|---:|---:|---|"]
        for name in sorted(entries):
            entry = entries[name]
            if "report" in entry:
                summary = entry["report"]["summary"]
                pss = summary.get("ram_pss_max_kib")
                lines.append(f"| `{name}` | "
                             f"{'—' if pss is None else round(pss / 1024, 1)} | "
                             f"{summary.get('cpu_system_average_percent')} % | "
                             f"{entry['report']['budget']['status']} |")
            else:
                lines.append(f"| `{name}` | — | — | {entry.get('error', 'no disponible')} |")
        lines.append("")
    failures: list[str] = []
    if args.strict:
        from app_budgets import APPS
        failures = strict_failures(report, set(APPS) if not args.skip_apps else set())
        if failures:
            lines += ["## Contratos no aprobados", "", *(f"- {failure}" for failure in failures), ""]
    (args.output_dir / "session-budget.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))

    states = []
    if "idle" in report:
        states.append(report["idle"]["budget"]["status"])
    if "apps" in report:
        states += [e["report"]["budget"]["status"] for e in report["apps"]["apps"].values() if "report" in e]
    return 1 if "fail" in states or failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
