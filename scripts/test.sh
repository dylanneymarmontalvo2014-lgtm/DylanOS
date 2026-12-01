#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

for script in scripts/*.sh; do
  bash -n "$script"
done
bash -n "$ROOT_DIR/install-deps.sh"

info_tool="$ROOT_DIR/configs/system/rootfs/usr/bin/dylanos-info"
wallpaper_tool="$ROOT_DIR/configs/system/rootfs/usr/bin/dylanos-wallpaper"
welcome_tool="$ROOT_DIR/configs/system/rootfs/usr/bin/dylanos-welcome"
[[ -f "$info_tool" ]] || { printf 'Missing executable: %s\\n' "$info_tool" >&2; exit 1; }
sh "$info_tool" --help >/dev/null
[[ -f "$wallpaper_tool" ]] || { printf 'Missing system command: wallpaper helper\\n' >&2; exit 1; }
sh "$wallpaper_tool" --help >/dev/null
[[ -f "$welcome_tool" ]] || { printf 'Missing system command: welcome helper\\n' >&2; exit 1; }
sh "$welcome_tool" --help >/dev/null
sh "$welcome_tool" --version | grep -Fxq 'Bienvenido a DylanOS'
sh "$info_tool" --version | grep -q '^DylanOS'
diagnostics_output="$(sh "$info_tool" --diagnose)"
[[ "$diagnostics_output" == *'Boot mode:'* ]]
[[ "$diagnostics_output" == *'Memory:'* ]]
[[ -f "$ROOT_DIR/configs/plasma/dylanos-welcome.desktop" ]]
[[ -f "$ROOT_DIR/configs/plasma/dylanos-welcome-autostart.desktop" ]]
bash "$ROOT_DIR/scripts/test-iso.sh" --help >/dev/null
if sh "$info_tool" --unsupported >/dev/null 2>&1; then
  printf 'dylanos-info unexpectedly accepted an invalid option\\n' >&2
  exit 1
fi
if sh "$wallpaper_tool" --unsupported >/dev/null 2>&1; then
  printf 'dylanos-wallpaper accepted an invalid option\\n' >&2
  exit 1
fi
if sh "$welcome_tool" --unsupported >/dev/null 2>&1; then
  printf 'dylanos-welcome accepted an invalid option\\n' >&2
  exit 1
fi

welcome_test_dir="$(mktemp -d)"
trap 'rm -rf -- "$welcome_test_dir"' EXIT
mkdir -p "$welcome_test_dir/bin" "$welcome_test_dir/home"
cat > "$welcome_test_dir/bin/kdialog" <<'KDLG'
#!/bin/sh
printf 'menu\n' >> "$DYLANOS_KDIALOG_LOG"
printf 'done\n'
KDLG
chmod 0755 "$welcome_test_dir/bin/kdialog"
env HOME="$welcome_test_dir/home" XDG_STATE_HOME="$welcome_test_dir/state" PATH="$welcome_test_dir/bin:$PATH" DYLANOS_KDIALOG_LOG="$welcome_test_dir/kdialog.log" sh "$welcome_tool" --autostart
env HOME="$welcome_test_dir/home" XDG_STATE_HOME="$welcome_test_dir/state" PATH="$welcome_test_dir/bin:$PATH" DYLANOS_KDIALOG_LOG="$welcome_test_dir/kdialog.log" sh "$welcome_tool" --autostart
[[ "$(wc -l < "$welcome_test_dir/kdialog.log")" -eq 1 ]]
env HOME="$welcome_test_dir/home" XDG_STATE_HOME="$welcome_test_dir/state" PATH="$welcome_test_dir/bin:$PATH" DYLANOS_KDIALOG_LOG="$welcome_test_dir/kdialog.log" sh "$welcome_tool" --force
[[ "$(wc -l < "$welcome_test_dir/kdialog.log")" -eq 2 ]]

python3 - <<'PY'
from pathlib import Path
import re
import struct
import xml.etree.ElementTree as ET

root = Path('.')
required_dirs = [
    'branding/icons', 'branding/splash', 'branding/wallpapers',
    'configs/bash', 'configs/plasma', 'configs/system', 'configs/zsh',
    'installer/calamares', 'packages/default', 'packages/development',
    'packages/gaming', 'packages/iot', 'themes/grub', 'themes/gtk',
    'themes/plasma', 'themes/sddm',
]
errors = []
# Catch broken local links in Markdown guides before publishing documentation.
from urllib.parse import unquote, urlsplit
markdown_link = re.compile(r'!?\[[^\]]*\]\(([^)]+)\)')
for document in sorted(root.rglob('*.md')):
    for destination in markdown_link.findall(document.read_text(encoding='utf-8')):
        destination = destination.strip().split(maxsplit=1)[0].strip('<>')
        parsed = urlsplit(destination)
        if parsed.scheme or parsed.netloc or not parsed.path:
            continue
        target = (document.parent / unquote(parsed.path)).resolve()
        if not target.exists():
            errors.append(f'broken local Markdown link: {document} -> {destination}')

for name in required_dirs:
    path = root / name
    if not path.is_dir() or not any(p.is_file() and p.name != '.gitkeep' for p in path.rglob('*')):
        errors.append(f'no implementation files in {name}')

markers = list(root.rglob('.gitkeep'))
if markers:
    errors.append('placeholder markers remain: ' + ', '.join(str(p) for p in markers))

for package_file in sorted((root / 'packages').glob('*/packages.list')):
    names = []
    for line_no, line in enumerate(package_file.read_text().splitlines(), 1):
        item = line.split('#', 1)[0].strip()
        if not item:
            continue
        if not re.fullmatch(r'[a-z0-9][a-z0-9+.-]*', item):
            errors.append(f'{package_file}:{line_no}: invalid package name {item!r}')
        names.append(item)
    if not names:
        errors.append(f'empty package list: {package_file}')
    if len(names) != len(set(names)):
        errors.append(f'duplicate package names in {package_file}')

for svg in sorted(root.rglob('*.svg')):
    try:
        ET.parse(svg)
    except ET.ParseError as exc:
        errors.append(f'invalid SVG {svg}: {exc}')

for png in [root / 'branding/splash/dylanos.png', root / 'branding/wallpapers/dylanos.png', root / 'themes/grub/background.png']:
    try:
        with png.open('rb') as stream:
            header = stream.read(24)
        if len(header) != 24 or header[:8] != b'\x89PNG\r\n\x1a\n':
            errors.append(f'invalid PNG header: {png}')
        else:
            width, height = struct.unpack('>II', header[16:24])
            if width < 1 or height < 1:
                errors.append(f'invalid PNG dimensions: {png}')
    except OSError as exc:
        errors.append(f'missing image {png}: {exc}')

for name in ['installer/calamares/settings.conf', 'installer/calamares/modules/unpackfs.conf', 'themes/grub/theme.txt']:
    if not (root / name).is_file() or (root / name).stat().st_size == 0:
        errors.append(f'missing or empty required config: {name}')

# Calamares expects a sequence of grouped show/exec phases, each containing
# module names, rather than a separate YAML mapping for every module.
settings = (root / 'installer/calamares/settings.conf').read_text().splitlines()
try:
    sequence_start = settings.index('sequence:')
    phase_lines = [line for line in settings[sequence_start + 1:] if line.startswith('  - ')]
    if phase_lines != ['  - show:', '  - exec:', '  - show:']:
        errors.append('Calamares sequence must group its show, exec, and finished phases')
    expected_modules = [
        '      - welcome', '      - locale', '      - keyboard', '      - partition',
        '      - users', '      - summary', '      - partition', '      - mount',
        '      - unpackfs', '      - machineid', '      - fstab', '      - locale',
        '      - keyboard', '      - localecfg', '      - users', '      - displaymanager',
        '      - networkcfg', '      - hwclock', '      - bootloader', '      - umount',
        '      - finished',
    ]
    actual_modules = [line for line in settings[sequence_start + 1:] if line.startswith('      - ')]
    if actual_modules != expected_modules:
        errors.append('Calamares sequence is missing or misordering required view/job modules')
except ValueError:
    errors.append('Calamares settings has no sequence section')

# Plasma packages: valid metadata, the files Plasma needs and a layout that
# only uses widgets shipped in the image or in this repository.
import json
for metadata in sorted(root.glob('themes/**/metadata.json')):
    try:
        json.loads(metadata.read_text(encoding='utf-8'))
    except ValueError as exc:
        errors.append(f'invalid JSON {metadata}: {exc}')
for lnf in ['org.dylanos.desktop', 'org.dylanos.light.desktop']:
    base = root / 'themes/look-and-feel' / lnf
    for name in ['metadata.json', 'contents/defaults', 'contents/previews/preview.png', 'contents/previews/fullscreenpreview.jpg']:
        if not (base / name).is_file():
            errors.append(f'missing {name} in global theme {lnf}')
for scheme in ['DylanOS', 'DylanOSLight']:
    text = (root / 'themes/plasma' / f'{scheme}.colors').read_text()
    for group in ['Window', 'View', 'Button', 'Header', 'Tooltip', 'Complementary', 'Selection']:
        if f'[Colors:{group}]' not in text:
            errors.append(f'{scheme}.colors has no [Colors:{group}] group')
layout = (root / 'themes/plasma/layout/org.kde.plasma.desktop-layout.js').read_text()
for plugin in re.findall(r'"(org\.dylanos\.[a-z.]+)"', layout):
    if not (root / 'themes/plasma/plasmoids' / plugin / 'metadata.json').is_file():
        errors.append(f'layout uses missing widget {plugin}')
for plasmoid in ['org.dylanos.sistema', 'org.dylanos.isla']:
    if not (root / 'themes/plasma/plasmoids' / plasmoid / 'contents/ui/main.qml').is_file():
        errors.append(f'missing QML for widget {plasmoid}')
    if plasmoid not in (root / 'scripts/build.sh').read_text():
        errors.append(f'scripts/build.sh does not install widget {plasmoid}')
if not (root / 'branding/icons/dylanos-orbita.svg').is_file():
    errors.append('missing round launcher icon dylanos-orbita.svg')
# Plasma style: the pill panel needs every frame piece, its mask and its margins.
import xml.etree.ElementTree as ET
style = root / 'themes/plasma/desktoptheme/DylanOS'
pieces = ['topleft', 'top', 'topright', 'left', 'center', 'right', 'bottomleft', 'bottom', 'bottomright']
needed = pieces + [f'mask-{p}' for p in pieces] + [f'shadow-{p}' for p in pieces] + [
    'thick-center', 'hint-top-margin', 'hint-bottom-margin', 'hint-left-margin', 'hint-right-margin',
    'thick-hint-top-margin', 'thick-hint-bottom-margin', 'thick-hint-left-margin', 'thick-hint-right-margin']
for variant in ['widgets', 'solid/widgets', 'translucent/widgets']:
    svg = style / variant / 'panel-background.svg'
    if not svg.is_file():
        errors.append(f'missing Plasma style file {svg.relative_to(root)}')
        continue
    ids = {el.get('id') for el in ET.parse(svg).iter()}
    for element in needed:
        if element not in ids:
            errors.append(f'{svg.relative_to(root)} has no element {element}')
if "name=DylanOS" not in (root / 'configs/plasma/plasmarc').read_text():
    errors.append('configs/plasma/plasmarc does not select the DylanOS Plasma style')

if errors:
    print('DylanOS checks failed:')
    for error in errors:
        print(f' - {error}')
    raise SystemExit(1)
print('DylanOS static checks passed.')
PY
