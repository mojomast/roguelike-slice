#!/usr/bin/env python3
"""Keep the Godot web shell on relative URLs and add a link back to the site."""

import re
import sys
from pathlib import Path


BACK = '<a class="site-back" href="../" style="position:fixed;z-index:20;left:8px;top:8px;padding:8px 12px;background:#06030f;color:#ffd13d;font-family:sans-serif;text-decoration:none">Site</a>'
ROOT_URL = re.compile(r"""(?:href|src|poster)\s*=\s*["']/(?!/)""", re.I)
ROOT_CSS = re.compile(r"""url\(\s*["']?/(?!/)""")


def main() -> None:
	path = Path(sys.argv[1] if len(sys.argv) > 1 else "build/site/play/index.html")
	text = path.read_text(encoding="utf-8")
	if 'href="../"' not in text:
		if "</body>" not in text:
			raise SystemExit("play shell has no </body>")
		text = text.replace("</body>", BACK + "</body>", 1)
		path.write_text(text, encoding="utf-8")
	if ROOT_URL.search(text) or ROOT_CSS.search(text):
		raise SystemExit("play shell has a root-absolute URL")
	print("play shell ok: %s" % path)


if __name__ == "__main__":
	main()
