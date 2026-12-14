#!/usr/bin/env bash
# Installs the Godot export templates that match tools/godot_version.txt, keeping
# only the ones this project exports with (Linux, Windows, single-threaded Web),
# which is about 200 MB on disk instead of the full 1.3 GB .tpz.
#   tools/release/install_templates.sh            # linux windows web
#   tools/release/install_templates.sh web linux  # only those
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/tools/godot_version.txt")"
FOLDER="${VERSION//-/.}"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$FOLDER"
PLATFORMS=("$@")
[[ ${#PLATFORMS[@]} -gt 0 ]] || PLATFORMS=(linux windows web)

declare -A FILES=(
  [linux]="linux_release.x86_64"
  [windows]="windows_release_x86_64.exe"
  [web]="web_nothreads_release.zip"
)
need=()
for p in "${PLATFORMS[@]}"; do
  f="${FILES[$p]:-}"
  [[ -n "$f" ]] || { echo "unknown platform: $p (linux|windows|web)" >&2; exit 2; }
  [[ -s "$DEST/$f" ]] || need+=("templates/$f")
done
if [[ ${#need[@]} -eq 0 ]]; then echo "Export templates $FOLDER already installed in $DEST"; exit 0; fi

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
URL="https://github.com/godotengine/godot-builds/releases/download/${VERSION}/Godot_v${VERSION}_export_templates.tpz"
echo "Downloading $URL"
curl -fsSL --retry 3 -o "$TMP/templates.zip" "$URL"
mkdir -p "$DEST"
unzip -q -j -o "$TMP/templates.zip" "${need[@]}" templates/version.txt -d "$DEST"
echo "Installed ${need[*]} to $DEST"
