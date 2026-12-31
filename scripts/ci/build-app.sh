#!/usr/bin/env bash
# Compila y prueba una app nativa de DylanOS fuera del chroot, con los mismos
# pasos que scripts/build.sh (CMake + Ninja, núcleos Rust y paquetes React),
# pero dentro de un contenedor Debian para CI.
#
# Uso: scripts/ci/build-app.sh <app> [directorio-de-build]
#
# Requiere las dependencias de packages/build/packages.list ya instaladas y
# root (o permisos de escritura) para instalar el módulo QML ThemeTokens.
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
APP="${1:-}"
BUILD_BASE="${2:-${RUNNER_TEMP:-/tmp}/dylanos-ci-build}"
JOBS="${DYLANOS_BUILD_JOBS:-$(nproc 2>/dev/null || echo 2)}"

APPS=(calculator dylanos-app-center dylanos-explorer dylanos-configuration
      dylanos-session-reveal dylanos-store dylanos-process dylanos-welcome
      dylanos-control-center-app)

usage() {
    printf 'Uso: %s <app> [directorio-de-build]\nApps: %s\n' "$0" "${APPS[*]}" >&2
}

if [[ -z "$APP" ]]; then usage; exit 2; fi
case " ${APPS[*]} " in
    *" $APP "*) ;;
    *) printf 'App desconocida: %s\n' "$APP" >&2; usage; exit 2 ;;
esac

export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}"
export QT_QUICK_BACKEND="${QT_QUICK_BACKEND:-software}"

# Módulo QML compartido: Explorer, Configuration y Process lo importan, así que
# debe estar en la ruta QML de Qt antes de compilar y de ejecutar sus tests.
install_theme_tokens() {
    local qml_dir
    qml_dir="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || echo /usr/lib/x86_64-linux-gnu/qt6/qml)"
    # Fuera de CI (sin root) se usa una ruta de import local en lugar de
    # escribir en el sistema.
    if [[ ! -w "$qml_dir" ]]; then
        qml_dir="$BUILD_BASE/qml"
        export QML_IMPORT_PATH="$qml_dir${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
    fi
    install -d "$qml_dir/ThemeTokens"
    install -m 0644 "$ROOT"/scripts/theme-tokens/ThemeTokens/* "$qml_dir/ThemeTokens/"
}

cmake_build() {
    local src="$1"; shift
    local build="$BUILD_BASE/$APP"
    cmake -S "$src" -B "$build" -GNinja -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=/usr -DBUILD_TESTING=ON "$@"
    cmake --build "$build" --parallel "$JOBS"
    if [[ -f "$build/CTestTestfile.cmake" ]]; then
        ctest --test-dir "$build" --output-on-failure
    else
        echo "$APP no define tests de CTest."
    fi
    DESTDIR="$BUILD_BASE/$APP-install" cmake --install "$build"
}

# Núcleo Rust sin dependencias externas: --offline basta. Su CMakeLists exige
# la libcore.a ya presente al configurar, así que se compila antes (build.sh
# hace lo mismo). Las acciones son subcomandos de cargo: test, build.
cargo_core() {
    local core="$1"; shift
    local action
    for action in "$@"; do
        (cd "$core" && cargo "$action" --release --offline --locked)
    done
}

npm_bundle() {
    (cd "$1" && npm ci --no-audit --no-fund && npm run build)
}

install_theme_tokens
case "$APP" in
    calculator|dylanos-app-center|dylanos-explorer|dylanos-configuration|dylanos-session-reveal)
        cmake_build "$ROOT/apps/$APP"
        ;;
    dylanos-store)
        cmake_build "$ROOT/apps/dylanos-store/src"
        ;;
    dylanos-process)
        cargo_core "$ROOT/apps/dylanos-process/core" build
        # La interfaz QML son unidades de compilación grandes: con muchos jobs
        # g++ se queda sin memoria (igual que en build.sh).
        JOBS=2 cmake_build "$ROOT/apps/dylanos-process"
        ;;
    dylanos-welcome)
        npm_bundle "$ROOT/apps/dylanos-welcome/ui"
        cargo_core "$ROOT/apps/dylanos-welcome/core" test build
        cmake_build "$ROOT/apps/dylanos-welcome"
        ;;
    dylanos-control-center-app)
        npm_bundle "$ROOT/apps/dylanos-control-center-app/ui"
        cargo_core "$ROOT/apps/dylanos-control-center-app/core" test build
        cmake_build "$ROOT/apps/dylanos-control-center-app"
        ;;
esac
printf 'App %s compilada y probada.\n' "$APP"
