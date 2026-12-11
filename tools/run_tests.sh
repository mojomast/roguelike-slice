#!/usr/bin/env bash
# Runs the GUT suite headless on Linux/macOS. Exit code 0 = all tests passed.
#   tools/run_tests.sh                       # whole suite
#   tools/run_tests.sh -gselect=test_round_sim.gd
# Godot lookup order: $GODOT, .godot-bin/, godot, godot4 (then downloads the
# pinned Linux build into .godot-bin/).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/tools/godot_version.txt")"
LOCAL="$ROOT/.godot-bin/Godot_v${VERSION}_linux.x86_64"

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
mkdir -p "$ROOT/test_results"
# Import pass registers class names, fonts and .uid files before tests run.
"$GODOT_BIN" --headless --path "$ROOT" --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --path "$ROOT" -s addons/gut/gut_cmdln.gd "$@"
