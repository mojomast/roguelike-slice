#!/usr/bin/env python3
"""Assemble the static site into build/site.

The manual HTML is generated from tools/site/extract_data.py so the pages
quote the game data. Media in site/media is copied through. Sprite strips
are copied from the art sets named by that extract.
"""

from __future__ import annotations

import html
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from extract_data import build_manual  # noqa: E402
from tres import repo_root_from  # noqa: E402


ROOT = repo_root_from(Path(__file__).resolve())
OUT = ROOT / "build" / "site"
SPRITE_PX = 72


def esc(value) -> str:
	return html.escape("" if value is None else str(value), quote=True)


def git_sha() -> str:
	try:
		return subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True).strip()
	except (subprocess.CalledProcessError, FileNotFoundError):
		return ""


def copy_static() -> None:
	if OUT.exists():
		shutil.rmtree(OUT)
	shutil.copytree(ROOT / "site", OUT)
	fonts = OUT / "fonts"
	fonts.mkdir(parents=True, exist_ok=True)
	for name in ("Bungee-Regular.ttf", "ChakraPetch-SemiBold.ttf", "OFL-Bungee.txt", "OFL-ChakraPetch.txt"):
		shutil.copy2(ROOT / "assets" / "fonts" / name, fonts / name)
	regions = OUT / "media" / "regions"
	regions.mkdir(parents=True, exist_ok=True)
	for index in range(1, 6):
		source = ROOT / "assets" / "ui" / "stage_select" / ("level_%d.webp" % index)
		if not source.is_file():
			raise SystemExit("missing stage-select preview %s" % source)
		shutil.copy2(source, regions / source.name)
	(OUT / ".nojekyll").write_text("", encoding="utf-8")


def attach_sprites(manual: dict) -> None:
	folder = OUT / "sprites"
	folder.mkdir(parents=True, exist_ok=True)
	seen: dict[str, str] = {}

	def rewrite(sprite):
		if not isinstance(sprite, dict) or sprite.get("skipped") or not sprite.get("file"):
			return None
		source = Path(sprite["file"])
		if not source.is_file():
			return None
		key = re.sub(r"[^a-z0-9_]+", "_", str(sprite.get("key") or source.stem).lower()).strip("_")
		if key not in seen:
			target = folder / (key + source.suffix.lower())
			shutil.copy2(source, target)
			seen[key] = "sprites/" + target.name
		frame_h = max(1, int(sprite["frame_h"]))
		frame_w = max(1, int(sprite["frame_w"]))
		scale = min(1.0, SPRITE_PX / frame_h)
		return {
			"src": seen[key],
			"frames": int(sprite["frames"]),
			"w": max(1, round(frame_w * scale)),
			"h": max(1, round(frame_h * scale)),
			"fps": sprite.get("fps") or 12,
			"loop": int(sprite.get("loop") or sprite["frames"]),
		}

	for sec in manual["sections"]:
		for item in sec.get("tables", []):
			for row in item["rows"]:
				if "sprite" in row:
					row["sprite"] = rewrite(row["sprite"])


def sprite_html(sprite: dict | None, label: str) -> str:
	if not sprite:
		return '<span class="sprite-missing">—</span>'
	# Concrete inline URLs resolve against manual.html, not an external stylesheet.
	return (
		'<span class="sprite" role="img" aria-label="%s" style="background-image:url(\'%s\');--frames:%d;--w:%d;--h:%d;--fps:%s"></span>'
		% (esc(label), esc(sprite["src"]), int(sprite["frames"]), int(sprite["w"]), int(sprite["h"]), esc(sprite["fps"]))
	)


def table_html(item: dict) -> str:
	columns = item["columns"]
	head = "".join("<th scope=\"col\">%s</th>" % esc(col["label"]) for col in columns)
	body = []
	for row in item["rows"]:
		search = " ".join(str(row.get(col["key"], "")) for col in columns if not col.get("sprite"))
		cells = []
		for col in columns:
			value = row.get(col["key"], "")
			if col.get("sprite"):
				name = row.get("name") or row.get("id") or ""
				cells.append("<td>%s</td>" % sprite_html(value if isinstance(value, dict) else None, name))
			else:
				cells.append("<td>%s</td>" % esc(value))
		body.append('<tr data-search="%s">%s</tr>' % (esc(search.lower()), "".join(cells)))
	return (
		'<div class="table-scroll" role="region" aria-label="%s table" tabindex="0"><table><caption>%s</caption><thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>'
		% (esc(item["caption"]), esc(item["caption"]), head, "".join(body))
	)


def manual_html(manual: dict) -> str:
	nav = []
	blocks = []
	for number, sec in enumerate(manual["sections"], start=1):
		nav.append('<a href="#%s"><span aria-hidden="true">%02d</span>%s</a>' % (esc(sec["id"]), number, esc(sec["title"])))
		parts = ['<section id="%s" class="manual-section" data-search="%s">' % (esc(sec["id"]), esc(sec["title"].lower()))]
		parts.append("<h2>%s</h2>" % esc(sec["title"]))
		if sec.get("source"):
			parts.append('<p class="source">Source: %s</p>' % esc(sec["source"]))
		for paragraph in sec.get("paragraphs", []):
			parts.append("<p>%s</p>" % esc(paragraph))
		for item in sec.get("tables", []):
			parts.append(table_html(item))
		if sec.get("cards"):
			from builds import cards_html
			parts.append(cards_html(sec))
		parts.append("</section>")
		blocks.append("".join(parts))
	return '<nav class="manual-nav" aria-label="Manual sections">%s</nav><div class="manual-body">%s</div>' % (
		"".join(nav),
		"".join(blocks),
	)


def region_html(manual: dict) -> str:
	tabs, panels = [], []
	for region in manual["regions"]:
		locked = region["classified"]
		ident, order = esc(region["id"]), int(region["order"])
		tabs.append('<a class="region-tab" id="tab-%s" href="#region-%s"><span>%02d</span>%s</a>' % (ident, ident, order, esc(region["card_name"])))
		if locked:
			visual = '<div class="region-visual classified-visual" role="img" aria-label="Classified region. Intel locked."><strong aria-hidden="true">?</strong><span>TRANSMISSION LOCKED</span></div>'
			facts = '<p class="classified-note">The final dossier stays sealed. Every route ends here.</p>'
		else:
			visual = '<div class="region-visual"><img src="%s" alt="%s stage preview" width="480" height="270" loading="lazy"><span aria-hidden="true">%02d</span></div>' % (esc(region["preview"]), esc(region["card_name"]), order)
			facts = '<dl><dt>End boss</dt><dd>%s</dd><dt>Weak point</dt><dd>%s</dd></dl>' % (esc(region["boss"]), esc(region["weak_point"]))
		panels.append('<article id="region-%s" class="region%s" aria-labelledby="region-title-%s">%s<div class="region-copy"><p class="eyebrow">%s</p><h3 id="region-title-%s">%s</h3><p>%s</p>%s</div></article>' % (
			ident, " is-locked" if locked else "", ident, visual,
			esc("05 / INTEL LOCKED" if locked else region["tagline"]), ident, esc(region["card_name"]),
			esc(region["lock_line"] if locked else region["briefing"]), facts,
		))
	return '<nav class="region-tabs" aria-label="Explore the five regions">%s</nav><div class="region-panels">%s</div>' % ("".join(tabs), "".join(panels))


def featured_builds_html(manual: dict) -> str:
	"""Use the same names, layer labels and captures as the generated build book."""
	section = next(sec for sec in manual["sections"] if sec["id"] == "builds")
	cards = {card["id"]: card for card in section["cards"]}
	public_regions = {region["id"] for region in manual["regions"] if not region["classified"]}
	parts = []
	for number, ident in enumerate(("sun_lance", "thunderang", "glacier_needle"), start=1):
		card = cards[ident]
		if card["capture"]["level"] not in public_regions:
			raise ValueError("homepage build capture reveals a classified region: %s" % ident)
		layers = "".join('<li>%s</li>' % esc(layer["name"]) for layer in card["layers"])
		parts.append('<article class="arsenal-feature"><a href="manual.html#builds" aria-label="Learn to assemble %s"><img src="%s" alt="%s gameplay capture" width="%d" height="%d" loading="lazy"></a><div class="feature-copy"><p class="eyebrow">BUILD STUDY / %02d</p><h3>%s</h3><p>%s</p><ul class="feature-layers" aria-label="Build layers">%s</ul></div></article>' % (
			esc(card["name"]), esc(card["image"]), esc(card["name"]), int(card["width"]), int(card["height"]), number,
			esc(card["name"]), esc(card["tagline"]), layers,
		))
	return "".join(parts)


def substitute(manual: dict) -> None:
	game = manual["game"]
	tokens = {
		"{{pitch}}": esc(game["pitch"]),
		"{{version}}": esc(game["version"]),
		"{{engine}}": esc(game["engine"]),
		"{{copyright}}": esc(manual["credits"]["copyright"]),
		"{{in_game}}": "<br>".join(esc(line) for line in manual["credits"]["in_game"].splitlines()),
		"{{regions}}": region_html(manual),
		"{{featured_builds}}": featured_builds_html(manual),
		"{{manual}}": manual_html(manual),
		"{{css}}": (OUT / "css" / "site.css").read_text(encoding="utf-8").replace('url("../fonts/', 'url("fonts/'),
	}
	for path in OUT.rglob("*.html"):
		text = path.read_text(encoding="utf-8")
		for key, value in tokens.items():
			text = text.replace(key, value)
		if "{{" in text:
			raise SystemExit("unreplaced token in %s" % path)
		path.write_text(text, encoding="utf-8")


def write_data(manual: dict) -> None:
	data = OUT / "data"
	data.mkdir(parents=True, exist_ok=True)
	(data / "manual.json").write_text(json.dumps(manual, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
	(data / "regions.json").write_text(json.dumps(manual["regions"], indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
	manifest = {
		"commit": git_sha(),
		"build_date": None,
		"version": manual["game"]["version"],
		"note": "File sizes are written when the Pages workflow packages this commit.",
		"files": [],
	}
	downloads = OUT / "downloads"
	downloads.mkdir(parents=True, exist_ok=True)
	(downloads / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def validate() -> None:
	index = (OUT / "index.html").read_text(encoding="utf-8")
	manual = (OUT / "manual.html").read_text(encoding="utf-8")
	pin = (ROOT / "tools" / "godot_version.txt").read_text(encoding="utf-8").strip().split("-", 1)[0]
	version = re.search(r'config/version="([^"]+)"', (ROOT / "project.godot").read_text(encoding="utf-8"))
	eyebrow = "v%s · Built with Godot %s · MIT" % (version.group(1), pin)
	if eyebrow not in index:
		raise SystemExit("homepage version line is not %s" % eyebrow)
	if "Godot 2.0.0" in index:
		raise SystemExit("homepage still labels the game version as a Godot version")
	if "power bar is a deck" not in index:
		raise SystemExit("homepage is missing the README pitch")
	if 'href="./play/"' not in index:
		raise SystemExit("homepage play link is not ./play/")
	if "Core Warden" not in manual or "CLASSIFIED" not in index:
		raise SystemExit("built pages are missing stage-select facts")
	if 'id="builds"' not in manual or "How to assemble" not in manual:
		raise SystemExit("manual is missing the builds gallery")
	needed = set(re.findall(r"media/builds/[a-z0-9_]+\.webp", manual))
	have = {path.name for path in (OUT / "media" / "builds").glob("*.webp")}
	missing = sorted(name for name in {Path(src).name for src in needed} if name not in have)
	if missing:
		raise SystemExit("builds gallery missing %s" % ", ".join(missing))
	gallery_bytes = sum(path.stat().st_size for path in (OUT / "media" / "builds").glob("*.webp"))
	if gallery_bytes <= 0 or gallery_bytes > 6 * 1024 * 1024:
		raise SystemExit("builds gallery is %d bytes" % gallery_bytes)
	for path in list(OUT.rglob("*.html")) + list(OUT.rglob("*.css")) + list(OUT.rglob("*.js")):
		text = path.read_text(encoding="utf-8")
		if re.search(r"""(?:href|src|poster)\s*=\s*["']/(?!/)""", text):
			raise SystemExit("root-absolute URL in %s" % path.relative_to(OUT))
		if re.search(r"""url\(\s*["']?/""", text):
			raise SystemExit("root-absolute CSS url in %s" % path.relative_to(OUT))
	print("site ok: %s" % OUT)


def main() -> None:
	copy_static()
	manual = build_manual(ROOT)
	attach_sprites(manual)
	write_data(manual)
	substitute(manual)
	validate()


if __name__ == "__main__":
	main()
