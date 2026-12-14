#!/usr/bin/env bash
# Packs the exported builds in build/ into release archives next to them, plus SHA256SUMS.
#   build/ShottyPewPew2-linux-x86_64.tar.gz   (keeps the executable bit)
#   build/ShottyPewPew2-web.zip               (index.html at the zip root: itch.io / any static host)
#   build/ShottyPewPew2-windows-x86_64.zip    (only when build/ShottyPewPew2.exe exists)
# Uses python3 for zip files so it works on boxes without the zip tool.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT/build"

make_zip() { # make_zip OUT.zip DIR_OR_FILE
  python3 - "$1" "$2" <<'PY'
import os, sys, zipfile
out, src = sys.argv[1], sys.argv[2]
if os.path.exists(out):
    os.remove(out)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    if os.path.isdir(src):
        for base, _dirs, files in os.walk(src):
            for name in sorted(files):
                if name.endswith(".import"):
                    continue
                path = os.path.join(base, name)
                z.write(path, os.path.relpath(path, src))
    else:
        z.write(src, os.path.basename(src))
PY
}

if [[ -f linux/ShottyPewPew2.x86_64 ]]; then
  tar -C linux -czf ShottyPewPew2-linux-x86_64.tar.gz ShottyPewPew2.x86_64
fi
if [[ -f web/index.html ]]; then make_zip ShottyPewPew2-web.zip web; fi
if [[ -f ShottyPewPew2.exe ]]; then make_zip ShottyPewPew2-windows-x86_64.zip ShottyPewPew2.exe; fi
sha256sum ShottyPewPew2-* > SHA256SUMS
ls -l ShottyPewPew2-* SHA256SUMS
