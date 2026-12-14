#!/usr/bin/env bash
# Exports release builds with the pinned Godot version (tools/godot_version.txt).
#   tools/release/export.sh                # linux + web (+ windows)
#   tools/release/export.sh web            # just the browser build
#   tools/release/export.sh linux windows
# Outputs (all under build/, which is git-ignored):
#   build/linux/ShottyPewPew2.x86_64   build/web/index.html (+ .pck/.wasm/.js)   build/ShottyPewPew2.exe
# Needs the matching export templates: tools/release/install_templates.sh installs them.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/tools/godot_version.txt")"
LOCAL="$ROOT/.godot-bin/Godot_v${VERSION}_linux.x86_64"
PLATFORMS=("$@")
[[ ${#PLATFORMS[@]} -gt 0 ]] || PLATFORMS=(linux web windows)

# The web export re-encodes assets/music with ffmpeg. Desktop exports do not.
if printf '%s\n' "${PLATFORMS[@]}" | grep -qx web; then
  if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "ffmpeg is required for the web export (music is re-encoded for that build only)." >&2
    exit 1
  fi
fi

find_godot() {
  if [[ -n "${GODOT:-}" && -x "${GODOT}" ]]; then echo "$GODOT"; return; fi
  if [[ -x "$LOCAL" ]]; then echo "$LOCAL"; return; fi
  for name in godot godot4; do
    if command -v "$name" >/dev/null 2>&1 && "$name" --version 2>/dev/null | grep -q '^4\.'; then
      command -v "$name"; return
    fi
  done
  echo "Downloading Godot $VERSION to .godot-bin/ ..." >&2
  mkdir -p "$ROOT/.godot-bin"
  curl -fsSL -o "$ROOT/.godot-bin/godot.zip" \
    "https://github.com/godotengine/godot/releases/download/${VERSION}/Godot_v${VERSION}_linux.x86_64.zip"
  unzip -q -o "$ROOT/.godot-bin/godot.zip" -d "$ROOT/.godot-bin"
  rm "$ROOT/.godot-bin/godot.zip"
  chmod +x "$LOCAL"
  echo "$LOCAL"
}

GODOT_BIN="$(find_godot)"
echo "Using $GODOT_BIN ($("$GODOT_BIN" --version))"
cd "$ROOT"
mkdir -p build; touch build/.gdignore   # keep the editor from importing exported files
# Import pass first: registers class names and builds the .godot/imported cache the exporter reads.
"$GODOT_BIN" --headless --path "$ROOT" --import >/dev/null 2>&1 || true

export_one() {
  local preset="$1" out="$2" log
  log="$(mktemp)"
  rm -rf "$(dirname "$ROOT/$out")"; mkdir -p "$(dirname "$ROOT/$out")"
  echo "== Exporting \"$preset\" -> $out"
  "$GODOT_BIN" --headless --path "$ROOT" --export-release "$preset" "$out" >"$log" 2>&1 || true
  grep -E "ERROR|SCRIPT ERROR|Parse Error|No export template|Failed|WebShrink:" "$log" || true
  if grep -q -E "WebShrink encoded no|WebShrink re-encoded no|WebShrink ffmpeg failed|WebShrink could not|WebShrink ffmpeg is missing" "$log"; then
    echo "export failed: WebShrink reported an error" >&2
    rm -f "$log"
    exit 1
  fi
  if [[ ! -s "$ROOT/$out" ]]; then
    echo "export failed: $out was not produced" >&2
    tail -n 40 "$log" >&2
    rm -f "$log"
    exit 1
  fi
  rm -f "$log"
}

# Fail the web export when the directory or any file reaches 100 MiB.
web_size_guard() {
  local limit=$((100 * 1024 * 1024))
  local pck="$ROOT/build/web/index.pck"
  local pck_bytes total=0 bytes file
  pck_bytes=$(wc -c < "$pck")
  pck_bytes=$((pck_bytes))
  while IFS= read -r line; do
    bytes=${line%% *}
    file=${line#* }
    total=$((total + bytes))
    if (( bytes >= limit )); then
      echo "web file exceeds 100 MiB (${bytes} bytes): $file" >&2
      exit 1
    fi
  done < <(find "$ROOT/build/web" -type f -printf '%s %p\n')
  echo "Web build: pck ${pck_bytes} bytes, directory ${total} bytes, limit ${limit}"
  if (( pck_bytes >= limit || total >= limit )); then
    echo "web build exceeds 100 MiB" >&2
    exit 1
  fi
}

for p in "${PLATFORMS[@]}"; do
  case "$p" in
    linux)   export_one "Linux" "build/linux/ShottyPewPew2.x86_64" ;;
    web)     export_one "Web" "build/web/index.html"
             web_size_guard ;;
    windows) mkdir -p "$ROOT/build"; echo "== Exporting \"Windows Desktop\" -> build/ShottyPewPew2.exe"
             "$GODOT_BIN" --headless --path "$ROOT" --export-release "Windows Desktop" build/ShottyPewPew2.exe 2>&1 \
               | grep -E "ERROR|SCRIPT ERROR|No export template|Failed" || true
             [[ -s "$ROOT/build/ShottyPewPew2.exe" ]] || { echo "export failed: build/ShottyPewPew2.exe not produced" >&2; exit 1; } ;;
    *) echo "unknown platform: $p (linux|web|windows)" >&2; exit 2 ;;
  esac
done
echo "Done. Sizes:"; du -sh "$ROOT"/build/* 2>/dev/null || true
