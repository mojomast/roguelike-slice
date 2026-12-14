#!/usr/bin/env python3
"""Fail if a Pages tree has a file at or over 100 MiB, or totals 900 MiB or more."""

import sys
from pathlib import Path


FILE_LIMIT = 100 * 1024 * 1024
TOTAL_LIMIT = 900 * 1024 * 1024


def main() -> None:
	root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/pages")
	files = [path for path in root.rglob("*") if path.is_file()]
	if not files:
		raise SystemExit("pages tree is empty: %s" % root)
	total = 0
	largest = 0
	worst = ""
	for path in files:
		size = path.stat().st_size
		total += size
		if size > largest:
			largest = size
			worst = str(path.relative_to(root))
		if size >= FILE_LIMIT:
			raise SystemExit("%s is %d bytes" % (path, size))
	if total >= TOTAL_LIMIT:
		raise SystemExit("pages tree is %d bytes" % total)
	print("pages size ok: %d files, %d bytes, largest %s %d" % (len(files), total, worst, largest))


if __name__ == "__main__":
	main()
