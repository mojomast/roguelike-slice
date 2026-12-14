#!/usr/bin/env bash
# Regenerates site/media/builds/*.webp from live autopilot runs.
# Each card is filmed with --weave-live. A named combo uses --weave=<id>.
# An unnamed stack uses --weave=<layer,layer,...>. See capture_builds.gd.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/tools/godot_version.txt")"
LOCAL="$ROOT/.godot-bin/Godot_v${VERSION}_linux.x86_64"

if [[ -n "${GODOT:-}" && -x "${GODOT}" ]]; then
	GODOT_BIN="$GODOT"
elif [[ -x "$LOCAL" ]]; then
	GODOT_BIN="$LOCAL"
elif command -v godot >/dev/null 2>&1; then
	GODOT_BIN="$(command -v godot)"
else
	echo "Godot 4.8 not found. Set GODOT or run tools/run_tests.sh once." >&2
	exit 1
fi

SHOTS="$(mktemp)"
python3 "$ROOT/tools/site/builds.py" --shots "$SHOTS" --root "$ROOT"
ONLY="${1:-}"
if [[ -n "$ONLY" ]]; then
	python3 - "$SHOTS" "$ONLY" <<'PY'
import json, sys
path, only = sys.argv[1], sys.argv[2]
shots = [shot for shot in json.loads(open(path, encoding="utf-8").read()) if shot["id"] == only]
if not shots:
    raise SystemExit("no shot named %s" % only)
open(path, "w", encoding="utf-8").write(json.dumps(shots, indent=2) + "\n")
PY
fi

cd "$ROOT"
exec "$GODOT_BIN" --path "$ROOT" --rendering-method gl_compatibility \
	-s tools/site/capture_builds.gd -- --weave-live --all --shots="$SHOTS"
