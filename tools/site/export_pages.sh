#!/usr/bin/env bash
# Build the GitHub Pages download zips. These presets set pages_pack, so
# backdrops and music use the same lossy pass as the browser export. The
# release presets are untouched and stay lossless.
set -euo pipefail
cd "$(dirname "$0")/../.."

if [[ -n "${GODOT:-}" ]]; then
	godot="$GODOT"
elif [[ -x .godot-bin/Godot_v4.8-stable_linux.x86_64 ]]; then
	godot=".godot-bin/Godot_v4.8-stable_linux.x86_64"
else
	godot="$(command -v godot)"
fi

which="${1:-both}"
mkdir -p build/downloads

export_one() {
	local preset="$1"
	local binary="$2"
	local zip_name="$3"
	echo "export-pages: $preset"
	mkdir -p "$(dirname "$binary")"
	local log
	log="$(mktemp)"
	set +e
	"$godot" --headless --path . --export-release "$preset" "$binary" 2>&1 | tee "$log"
	local status=${PIPESTATUS[0]}
	set -e
	if [[ "$status" -ne 0 ]]; then
		echo "export-pages: $preset exited $status" >&2
		exit "$status"
	fi
	if ! grep -q "WebShrink: lossy textures=" "$log"; then
		echo "export-pages: shrink summary missing; pages_pack did not run" >&2
		exit 1
	fi
	# ffmpeg failures mean the music stayed full-bitrate. A zero texture or
	# music count is not, by itself, a failure: the second preset in one
	# Godot project reuses the customization cache, so the callbacks do not
	# run again and the counters stay 0 while the cached lossy resources
	# are still packed. The payload cap below is what proves the pack shrank.
	if grep -q -E "WebShrink ffmpeg failed|WebShrink could not|WebShrink ffmpeg is missing" "$log"; then
		echo "export-pages: WebShrink reported an error" >&2
		exit 1
	fi
	rm -f "$log"
	python3 - "$binary" "build/downloads/$zip_name" << 'PY'
import hashlib
import sys
import zipfile
from pathlib import Path


def packed_payload_bytes(data: bytes) -> int:
    if len(data) < 12 or data[-4:] != b"GDPC":
        raise SystemExit("embedded pck footer missing")
    directory_size = int.from_bytes(data[-12:-4], "little")
    start = len(data) - directory_size - 12
    if data[start:start + 4] != b"GDPC":
        raise SystemExit("embedded pck header missing")
    version = int.from_bytes(data[start + 4:start + 8], "little")
    if version < 3:
        raise SystemExit("unexpected pck version %d" % version)
    # version, major, minor, patch, flags, then file base and directory offset.
    dir_offset = int.from_bytes(data[start + 32:start + 40], "little")
    pos = start + dir_offset
    count = int.from_bytes(data[pos:pos + 4], "little")
    pos += 4
    total = 0
    for _ in range(count):
        length = int.from_bytes(data[pos:pos + 4], "little")
        pos += 4 + length
        pos += 8
        size = int.from_bytes(data[pos:pos + 8], "little")
        pos += 8 + 16 + 4
        total += size
    return total


binary = Path(sys.argv[1])
dest = Path(sys.argv[2])
limit = 100 * 1024 * 1024
# Shrunk payload is about 36 MiB. The lossless desktop pack is far above this.
payload_limit = 80 * 1024 * 1024
if not binary.is_file():
    raise SystemExit("missing %s" % binary)
payload = packed_payload_bytes(binary.read_bytes())
print("export-pages: %s payload %d bytes" % (binary, payload))
if payload > payload_limit:
    raise SystemExit("%s pack is %d bytes, pages_pack did not shrink it" % (binary, payload))
dest.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(dest, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
    archive.write(binary, binary.name)
digest = hashlib.sha256(dest.read_bytes()).hexdigest()
size = dest.stat().st_size
print("export-pages: %s %d bytes sha256 %s" % (dest, size, digest))
if size >= limit:
    raise SystemExit("%s is %d bytes, over the 100 MiB Pages file cap" % (dest, size))
PY
}

case "$which" in
	linux) export_one "Linux Pages" build/pages-pack/linux/ShottyPewPew2.x86_64 ShottyPewPew2-linux-x86_64.zip ;;
	windows) export_one "Windows Pages" build/pages-pack/windows/ShottyPewPew2.exe ShottyPewPew2-windows-x86_64.zip ;;
	both)
		export_one "Linux Pages" build/pages-pack/linux/ShottyPewPew2.x86_64 ShottyPewPew2-linux-x86_64.zip
		export_one "Windows Pages" build/pages-pack/windows/ShottyPewPew2.exe ShottyPewPew2-windows-x86_64.zip
		;;
	*) echo "usage: tools/site/export_pages.sh [linux|windows|both]" >&2; exit 2 ;;
esac
