#!/usr/bin/env bash
# Bibliotecas de ejecución de los binarios que DylanOS compila en el chroot.
#
# Store, Explorer, Welcome y el resto se instalan con `cmake --install`, fuera
# de dpkg: ningún paquete declara que dependen de libqcoro6core0t64, libflatpak0
# y compañía. Esas bibliotecas entran como dependencias de los -dev y, al
# purgarlos, APT las da por huérfanas y `autoremove` se las lleva. La ISO
# 1.1.0-pre-beta se publicó así con una Store que no arrancaba.
#
#   runtime-libs.sh keep    marca como manuales los paquetes que las aportan
#   runtime-libs.sh verify  falla si a un binario propio le falta una biblioteca
#
# Se ejecuta DENTRO del chroot: `keep` antes de las purgas y `verify` después
# del autoremove.

set -euo pipefail

SEARCH_DIRS=(/usr/bin /usr/sbin /usr/libexec /usr/lib/x86_64-linux-gnu)

propios_elf() {
    local owned
    owned="$(mktemp)"
    cat /var/lib/dpkg/info/*.list | sort -u > "$owned"
    find "${SEARCH_DIRS[@]}" -xdev -type f 2>/dev/null | sort -u | comm -23 - "$owned" |
        while IFS= read -r f; do
            if [ "$(head -c4 "$f" 2>/dev/null | od -An -c | tr -d ' \n')" = '177ELF' ]; then
                printf '%s\n' "$f"
            fi
        done
    rm -f "$owned"
}

keep() {
    local libs pkgs
    # ldd y dpkg -S devuelven error por cada ruta que no reconocen (la variante
    # sin /usr de cada biblioteca, por ejemplo): se toma lo que sí resolvieron.
    libs="$(propios_elf | xargs -r -d '\n' ldd 2>/dev/null |
        awk '$2 == "=>" && $3 ~ /^\// { print $3 }' | xargs -r realpath -e 2>/dev/null | sort -u)" || true
    [ -n "$libs" ] || { echo "runtime-libs: no hay binarios propios que proteger"; return 0; }
    # dpkg puede registrar la ruta con /usr o sin él (usrmerge): se consultan ambas.
    pkgs="$(printf '%s\n' "$libs" | awk '{ print; sub(/^\/usr/, ""); print }' |
        xargs -r -d '\n' dpkg -S 2>/dev/null | cut -d: -f1 | tr ',' '\n' | awk 'NF { print $1 }' | sort -u)" || true
    [ -n "$pkgs" ] || return 0
    # shellcheck disable=SC2086
    apt-mark manual $pkgs >/dev/null
    echo "runtime-libs: $(printf '%s\n' "$pkgs" | wc -l) paquetes de bibliotecas marcados como manuales"
}

verify() {
    local f soname faltan=0 lista
    lista="$(mktemp)"
    propios_elf > "$lista"
    while IFS= read -r f; do
        for soname in $(ldd "$f" 2>/dev/null | awk '$2 == "=>" && $3 == "not" { print $1 }'); do
            # Los plugins (p. ej. los backends de la Store) resuelven bibliotecas
            # privadas por el RUNPATH del ejecutable que los carga: basta con que
            # existan en el sistema.
            if [ -z "$(find /usr/lib -name "$soname" -print -quit 2>/dev/null)" ]; then
                echo "runtime-libs: $f necesita $soname y no está instalada" >&2
                faltan=1
            fi
        done
    done < "$lista"
    rm -f "$lista"
    [ "$faltan" -eq 0 ] || return 1
    echo "runtime-libs: todos los binarios propios encuentran sus bibliotecas"
}

case "${1:-}" in
    keep) keep ;;
    verify) verify ;;
    *) echo "uso: $0 keep|verify" >&2; exit 2 ;;
esac
