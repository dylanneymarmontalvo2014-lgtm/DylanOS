#!/usr/bin/env python3
"""Sonda de fluidez de la sesión gráfica real.

Mide tres cosas que el arnés de `/proc` no puede ver:

* **FPS y frame pacing**: intervalos entre fotogramas presentados por el
  compositor, con p50/p95/peor y cuántos se salen del presupuesto.
* **Latencia de presentación**: tiempo entre pedir un cambio visual y verlo
  presentado en pantalla (lo que percibe el usuario al pulsar algo).
* **Latencia del bucle de eventos**: cuánto tarda el hilo de interfaz en
  atender un temporizador de 0 ms mientras hay animación, que es lo que se
  nota como «la ventana no responde».

Se ejecuta dentro de la sesión (X11 o Wayland) con Qt Quick real, no
`offscreen`, y escribe JSON por stdout. No inventa valores: si no hay sesión
gráfica, falla con un mensaje claro.

Uso:
    ui_probe.py --seconds 20 [--json salida.json]
"""
from __future__ import annotations

import argparse
import json
import os
import statistics
import sys
import tempfile
import time

QML = """
import QtQuick

Item {
    id: raiz
    width: 480
    height: 240

    Rectangle {
        id: caja
        width: 120
        height: 120
        anchors.centerIn: parent
        radius: 16
        color: "#DC143C"

        // Animación continua: mantiene el bucle de render activo, que es la
        // condición real de una interfaz en uso.
        NumberAnimation on rotation {
            from: 0
            to: 360
            duration: 2400
            loops: Animation.Infinite
        }
    }

    // El cambio que mide la latencia de presentación: alterna el color.
    property bool alterno: false
    Rectangle {
        width: 8
        height: 8
        x: raiz.alterno ? 8 : raiz.width - 16
        y: 8
        color: "#FFFFFF"
    }
}
"""


def percentile(values: list[float], q: float) -> float:
    if not values:
        return float("nan")
    ordered = sorted(values)
    pos = (len(ordered) - 1) * q
    low = int(pos)
    high = min(low + 1, len(ordered) - 1)
    frac = pos - low
    return ordered[low] * (1 - frac) + ordered[high] * frac


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seconds", type=float, default=20.0, help="ventana de medida")
    parser.add_argument("--warmup", type=float, default=3.0, help="segundos descartados al inicio")
    parser.add_argument("--json", help="archivo de salida (además de stdout)")
    parser.add_argument("--target-fps", type=float, default=60.0)
    args = parser.parse_args()

    if not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
        print("ui_probe: no hay sesión gráfica (DISPLAY/WAYLAND_DISPLAY vacíos)", file=sys.stderr)
        return 2

    try:
        from PySide6.QtCore import QTimer, QUrl
        from PySide6.QtGui import QGuiApplication
        from PySide6.QtQuick import QQuickView
    except ImportError as exc:  # pragma: no cover - depende del entorno
        print(f"ui_probe: falta PySide6 QtQuick ({exc})", file=sys.stderr)
        return 2

    app = QGuiApplication(sys.argv[:1])

    qml_path = os.path.join(tempfile.mkdtemp(prefix="dylanos-ui-probe-"), "probe.qml")
    with open(qml_path, "w", encoding="utf-8") as fh:
        fh.write(QML)

    view = QQuickView()
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setWidth(480)
    view.setHeight(240)
    view.setTitle("DylanOS UI probe")
    view.setSource(QUrl.fromLocalFile(qml_path))
    if view.status() == QQuickView.Error:
        for err in view.errors():
            print(f"ui_probe: {err.toString()}", file=sys.stderr)
        return 2
    view.show()

    samples: list[dict] = []
    start = time.perf_counter()
    state = {"last_swap": None, "pending_request": None, "elapsed": 0.0}

    def on_swap() -> None:
        now = time.perf_counter()
        if state["last_swap"] is not None:
            samples.append({"dt": now - state["last_swap"], "latency": None})
        state["last_swap"] = now
        if state["pending_request"] is not None and samples:
            samples[-1]["latency"] = (now - state["pending_request"]) * 1000.0
            state["pending_request"] = None

    view.frameSwapped.connect(on_swap)

    # Pedir un cambio visual cada 200 ms para medir la latencia de presentación.
    probe_timer = QTimer()
    probe_timer.setInterval(200)

    def request_change() -> None:
        root = view.rootObject()
        if root is not None:
            state["pending_request"] = time.perf_counter()
            root.setProperty("alterno", not bool(root.property("alterno")))

    probe_timer.timeout.connect(request_change)
    probe_timer.start()

    # Latencia del bucle de eventos: temporizador de 0 ms encadenado.
    loop_latencies: list[float] = []
    hop = {"at": None}

    def schedule() -> None:
        hop["at"] = time.perf_counter()
        QTimer.singleShot(0, on_hop)

    def on_hop() -> None:
        if hop["at"] is not None and app_started():
            loop_latencies.append((time.perf_counter() - hop["at"]) * 1000.0)
        QTimer.singleShot(50, schedule)

    def app_started() -> bool:
        return (time.perf_counter() - start) > args.warmup

    QTimer.singleShot(100, schedule)

    def finish() -> None:
        state["elapsed"] = time.perf_counter() - start
        deltas = [s["dt"] for s in samples if s["dt"] > 0]
        latencies = [s["latency"] for s in samples if s["latency"] is not None]
        if not deltas:
            print("ui_probe: el compositor no presentó fotogramas", file=sys.stderr)
            app.exit(3)
            return
        # Descartar el calentamiento de la ventana.
        threshold = args.warmup
        acc = 0.0
        usable = []
        for dt in deltas:
            acc += dt
            if acc >= threshold:
                usable.append(dt)
        if not usable:
            usable = deltas
        target_ms = 1000.0 / args.target_fps
        jank = sum(1 for dt in usable if dt * 1000.0 > target_ms * 1.5)
        result = {
            "session": "x11" if os.environ.get("DISPLAY") else "wayland",
            "window_seconds": round(state["elapsed"], 2),
            "frames": len(usable),
            "fps_avg": round(len(usable) / sum(usable), 2) if sum(usable) else 0.0,
            "frame_ms": {
                "p50": round(percentile(usable, 0.50) * 1000.0, 2),
                "p95": round(percentile(usable, 0.95) * 1000.0, 2),
                "max": round(max(usable) * 1000.0, 2),
            },
            "jank_frames": jank,
            "jank_percent": round(100.0 * jank / len(usable), 2),
            "present_latency_ms": {
                "p50": round(percentile(latencies, 0.50), 2) if latencies else None,
                "p95": round(percentile(latencies, 0.95), 2) if latencies else None,
                "max": round(max(latencies), 2) if latencies else None,
                "samples": len(latencies),
            },
            "event_loop_latency_ms": {
                "p50": round(percentile(loop_latencies, 0.50), 2) if loop_latencies else None,
                "p95": round(percentile(loop_latencies, 0.95), 2) if loop_latencies else None,
                "max": round(max(loop_latencies), 2) if loop_latencies else None,
                "samples": len(loop_latencies),
            },
            "renderer": os.environ.get("QT_QUICK_BACKEND", "auto"),
            "target_fps": args.target_fps,
        }
        # La mediana de frame_ms se informa también como estadístico de pacing.
        text = json.dumps(result, ensure_ascii=False, indent=1)
        if args.json:
            with open(args.json, "w", encoding="utf-8") as fh:
                fh.write(text + "\n")
        print(text)
        app.exit(0)

    QTimer.singleShot(int(args.warmup * 1000 + args.seconds * 1000), finish)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
