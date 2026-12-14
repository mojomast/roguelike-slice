#!/usr/bin/env python3
"""Write downloads/manifest.json beside the Pages zips."""

import hashlib
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path


NAMES = {
	"ShottyPewPew2-windows-x86_64.zip": "windows",
	"ShottyPewPew2-linux-x86_64.zip": "linux",
}


def main() -> None:
	folder = Path(sys.argv[1] if len(sys.argv) > 1 else "build/site/downloads")
	files = []
	for name, file_id in NAMES.items():
		path = folder / name
		if not path.is_file():
			raise SystemExit("missing %s" % path)
		data = path.read_bytes()
		files.append({
			"id": file_id,
			"name": name,
			"bytes": len(data),
			"sha256": hashlib.sha256(data).hexdigest(),
		})
	commit = os.environ.get("PAGES_COMMIT", "")
	if not commit:
		raise SystemExit("PAGES_COMMIT is empty")
	manifest = {
		"commit": commit,
		"build_date": datetime.now(timezone.utc).strftime("%Y-%m-%d"),
		"note": "Pages zips use the browser export's backdrop and music compression. Tagged GitHub Releases carry the full lossless archives.",
		"files": files,
	}
	(folder / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
	print("manifest: %s" % (folder / "manifest.json"))


if __name__ == "__main__":
	main()
