#!/usr/bin/env bash
# Construit l'export web dans build/web. Usage : GODOT=/chemin/godot tools/build_web.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

rm -rf build/web
mkdir -p build/web
touch build/.gdignore
"$GODOT" --headless --path . --export-release Web build/web/index.html
# Godot peut sortir en code 0 malgré un export raté.
test -s build/web/index.wasm
test -s build/web/index.pck
cp web/manifest.webmanifest web/icon-192.png web/icon-512.png icon.svg build/web/
