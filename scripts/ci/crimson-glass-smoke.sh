#!/usr/bin/env bash
# Prueba de compatibilidad de Crimson Glass con un binario real de
# DylanOS Configuration, en un HOME aislado y sin sesión Plasma:
#
#   1. aplica el perfil sin interfaz y comprueba lo que genera;
#   2. vuelve a aplicarlo y exige que el respaldo original no cambie;
#   3. carga la página Crimson Glass (acento de fábrica y acento forzado);
#   4. desactiva el perfil y exige que se restauren las claves originales.
#
# Uso: scripts/ci/crimson-glass-smoke.sh <ruta-a-dylanos-configuration>
set -Eeuo pipefail

BIN="${1:-}"
if [[ -z "$BIN" || ! -x "$BIN" ]]; then
    echo "Uso: $0 <ruta-a-dylanos-configuration>" >&2
    exit 2
fi
BIN="$(cd -- "$(dirname -- "$BIN")" && pwd)/$(basename -- "$BIN")"

SANDBOX="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/crimson-glass.XXXXXX")"
trap 'rm -rf -- "$SANDBOX"' EXIT

export HOME="$SANDBOX/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_RUNTIME_DIR="$SANDBOX/runtime"
export QT_QPA_PLATFORM=offscreen
export QT_QUICK_BACKEND=software
# Sin bus de sesión: el servicio debe degradar sin KWin ni Plasma.
export DBUS_SESSION_BUS_ADDRESS="unix:path=$SANDBOX/no-bus"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

STATE="$XDG_STATE_HOME/dylanos/crimson-glass"
THEME="$XDG_DATA_HOME/plasma/desktoptheme/DylanOS-Crimson-Glass"

fail() { printf '✗ %s\n' "$*" >&2; exit 1; }
ok() { printf '✓ %s\n' "$*"; }

# Valores previos del usuario que la recuperación debe devolver intactos.
printf '[Plugins]\nblurEnabled=true\n' > "$XDG_CONFIG_HOME/kwinrc"
printf '[General]\nAccentColor=47,123,232\n' > "$XDG_CONFIG_HOME/kdeglobals"
cp "$XDG_CONFIG_HOME/kwinrc" "$SANDBOX/kwinrc.original"
cp "$XDG_CONFIG_HOME/kdeglobals" "$SANDBOX/kdeglobals.original"

# ── 1. Aplicar ──────────────────────────────────────────────────────────────
"$BIN" --apply-crimson-glass --headless || fail "--apply-crimson-glass terminó con código $?"
for file in \
    "$STATE/backup.json" \
    "$THEME/metadata.json" \
    "$THEME/dialogs/background.svg" \
    "$THEME/widgets/panel-background.svg" \
    "$THEME/translucent/dialogs/background.svg" \
    "$THEME/translucent/widgets/panel-background.svg" \
    "$XDG_CONFIG_HOME/gtk-3.0/settings.ini" \
    "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"; do
    [[ -s "$file" ]] || fail "No se generó ${file#"$HOME"/}"
done
grep -q '^theme=__aurorae__svg__DylanOS-Crimson-Glass' "$XDG_CONFIG_HOME/kwinrc" \
    || fail "kwinrc no selecciona la decoración Aurorae de Crimson Glass"
grep -q '^\[Effect-blur\]' "$XDG_CONFIG_HOME/kwinrc" || fail "kwinrc no configura el blur"
python3 - "$THEME" "$STATE/backup.json" <<'PY'
import json, sys, xml.etree.ElementTree as ET
from pathlib import Path
theme, backup = Path(sys.argv[1]), Path(sys.argv[2])
for svg in theme.rglob("*.svg"):
    ET.parse(svg)
json.loads((theme / "metadata.json").read_text(encoding="utf-8"))
entries = json.loads(backup.read_text(encoding="utf-8"))
blur = entries.get("kwinrc|Plugins|blurEnabled")
assert blur and blur["present"] and blur["value"] == "true", "el respaldo no guardó blurEnabled=true"
PY
ok "Perfil aplicado: tema de usuario, KWin, GTK y respaldo correctos"

# ── 2. Idempotencia del respaldo ────────────────────────────────────────────
before="$(sha256sum "$STATE/backup.json")"
"$BIN" --apply-crimson-glass --headless || fail "La segunda aplicación falló"
[[ "$(sha256sum "$STATE/backup.json")" == "$before" ]] \
    || fail "Reaplicar sobrescribió el respaldo con valores de Crimson Glass"
ok "Reaplicar conserva el respaldo original"

# ── 3. Página Crimson Glass ─────────────────────────────────────────────────
qml_errors='ReferenceError|TypeError|is not a type|is not installed|module ".*" .*not|Cannot assign|Binding loop|failed to load|Unable to assign'
smoke() {
    local label="$1"; shift
    local log="$SANDBOX/smoke-$label.log"
    if ! env "$@" "$BIN" --page crimson-glass --smoke 2>"$log"; then
        cat "$log" >&2
        fail "La página Crimson Glass no cargó ($label)"
    fi
    if grep -Eq "$qml_errors" "$log"; then
        cat "$log" >&2
        fail "Errores QML en la página Crimson Glass ($label)"
    fi
    ok "Página Crimson Glass cargada ($label)"
}
smoke acento-sistema
smoke acento-forzado DYLANOS_ACCENT='#2f7be8'

# ── 4. Recuperación ─────────────────────────────────────────────────────────
# QSettings guarda el grupo General de INI como [%General].
mkdir -p "$XDG_CONFIG_HOME/dylanos"
printf '[%%General]\nenabled=false\n' > "$XDG_CONFIG_HOME/dylanos/crimson-glass.conf"
"$BIN" --apply-crimson-glass --headless || fail "La recuperación terminó con código $?"
[[ ! -e "$STATE/backup.json" ]] || fail "La recuperación no consumió el respaldo"
grep -qx 'blurEnabled=true' "$XDG_CONFIG_HOME/kwinrc" || fail "kwinrc no recuperó blurEnabled=true"
if grep -q '__aurorae__svg__DylanOS-Crimson-Glass' "$XDG_CONFIG_HOME/kwinrc"; then
    fail "kwinrc conserva la decoración de Crimson Glass tras recuperar"
fi
grep -qx 'AccentColor=47,123,232' "$XDG_CONFIG_HOME/kdeglobals" \
    || fail "kdeglobals no recuperó el acento del usuario"
ok "Desactivar restaura las claves originales del usuario"

echo 'Compatibilidad de Crimson Glass: OK'
