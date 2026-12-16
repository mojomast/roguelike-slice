#!/usr/bin/env python3
"""Release-site contracts against a fresh build; no engine/network/packages.

Run: python3 tools/site/test_site_ui.py
Node runs the shipped filter scripts against generated-content DOM fixtures.
Viewport checks and browser integration remain the independent browser review.
"""

from __future__ import annotations

import contextlib
import copy
import io
import json
import re
import shutil
import subprocess
import tempfile
import unittest
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit

import build_site


class Element:
	def __init__(self, tag: str, attrs=()) -> None:
		self.tag = tag
		self.attrs = dict(attrs)
		self.children: list[Element | str] = []

	@property
	def text(self) -> str:
		return "".join(child.text if isinstance(child, Element) else child for child in self.children)

	def all(self, tag: str = "", cls: str = "") -> list[Element]:
		found = []
		for child in self.children:
			if not isinstance(child, Element):
				continue
			if (not tag or child.tag == tag) and (not cls or cls in child.attrs.get("class", "").split()):
				found.append(child)
			found.extend(child.all(tag, cls))
		return found


class Document(HTMLParser):
	VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"}

	def __init__(self, source: str) -> None:
		super().__init__(convert_charrefs=True)
		self.root = Element("document")
		self.stack = [self.root]
		self.feed(source)

	def handle_starttag(self, tag: str, attrs) -> None:
		node = Element(tag, attrs)
		self.stack[-1].children.append(node)
		if tag not in self.VOID:
			self.stack.append(node)

	def handle_endtag(self, tag: str) -> None:
		for index in range(len(self.stack) - 1, 0, -1):
			if self.stack[index].tag == tag:
				self.stack = self.stack[:index]
				break

	def handle_data(self, data: str) -> None:
		self.stack[-1].children.append(data)


class SiteUiTest(unittest.TestCase):
	@classmethod
	def setUpClass(cls) -> None:
		cls.temp = tempfile.TemporaryDirectory(prefix="spp-site-ui-")
		cls.original_out = build_site.OUT
		cls.out = Path(cls.temp.name) / "site"
		build_site.OUT = cls.out
		try:
			with contextlib.redirect_stdout(io.StringIO()):
				build_site.main()
			cls.source = {name: (cls.out / name).read_text(encoding="utf-8") for name in ("index.html", "manual.html")}
			cls.pages = {name: Document(text).root for name, text in cls.source.items()}
			cls.manual = json.loads((cls.out / "data/manual.json").read_text(encoding="utf-8"))
		except Exception:
			build_site.OUT = cls.original_out
			cls.temp.cleanup()
			raise

	@classmethod
	def tearDownClass(cls) -> None:
		build_site.OUT = cls.original_out
		cls.temp.cleanup()

	def test_pages_have_unique_landmarks_and_no_template_tokens(self) -> None:
		for name, page in self.pages.items():
			with self.subTest(page=name):
				self.assertNotIn("{{", self.source[name])
				self.assertEqual(len(page.all("main")), 1)
				self.assertEqual(len(page.all("h1")), 1)
				ids = [node.attrs["id"] for node in page.all() if "id" in node.attrs]
				self.assertEqual(len(ids), len(set(ids)), "duplicate anchors")
				for node in page.all():
					for attr in ("aria-controls", "aria-labelledby", "aria-describedby"):
						for ident in node.attrs.get(attr, "").split():
							self.assertIn(ident, ids, f"{attr} has no target")

	def test_local_assets_links_and_fragments_resolve_under_a_project_subpath(self) -> None:
		# The workflow adds these three outputs after the static Python build.
		packaged = {"play/", "downloads/ShottyPewPew2-windows-x86_64.zip", "downloads/ShottyPewPew2-linux-x86_64.zip"}
		for name, page in self.pages.items():
			for node in page.all():
				for attr in ("href", "src", "poster"):
					url = node.attrs.get(attr)
					if not url:
						continue
					parts = urlsplit(url)
					if parts.scheme or parts.netloc:
						continue
					self.assertFalse(parts.path.startswith("/"), url)
					if parts.path.removeprefix("./") in packaged:
						continue
					path = (self.out / unquote(parts.path or name)).resolve()
					self.assertTrue(path.is_relative_to(self.out), url)
					if path.is_dir():
						path /= "index.html"
					self.assertTrue(path.is_file(), f"{name}: {url}")
					if parts.fragment:
						ids = {item.attrs.get("id") for item in Document(path.read_text()).root.all()}
						self.assertIn(unquote(parts.fragment), ids, f"broken anchor: {url}")
		for path in [*self.out.glob("*.html"), *self.out.glob("css/*.css")]:
			for url in re.findall(r"url\(['\"]?([^'\")]+)['\"]?\)", path.read_text()):
				self.assertTrue((path.parent / url).is_file(), f"missing CSS asset {url}")

	def test_sprite_background_urls_are_concrete_and_document_relative_under_project_subpaths(self) -> None:
		expected = [row["sprite"]["src"] for section in self.manual["sections"] for table in section.get("tables", []) for row in table["rows"] if row.get("sprite")]
		sprites = self.pages["manual.html"].all("span", "sprite")
		self.assertTrue(sprites, "manual must exercise real sprite backgrounds")
		self.assertEqual(len(sprites), len(expected))
		for sprite, source in zip(sprites, expected):
			declarations = dict(part.split(":", 1) for part in sprite.attrs["style"].split(";") if ":" in part)
			# Checking that a URL exists somewhere in HTML misses custom-property
			# substitution, where the consuming external stylesheet changes its base.
			background = declarations.get("background-image", "").strip()
			match = re.fullmatch(r"url\(['\"]?([^'\")]+)['\"]?\)", background)
			self.assertIsNotNone(match, "sprite URL must be a concrete inline background-image")
			self.assertFalse(any(key.startswith("--") and "url(" in value for key, value in declarations.items()))
			self.assertEqual(match.group(1), source)
			for prefix in ("/", "/project/release/"):
				requested = urlsplit(urljoin(prefix + "manual.html", match.group(1))).path
				self.assertEqual(requested, prefix + source, "sprite must resolve from the page, not css/")
				self.assertTrue((self.out / unquote(requested.removeprefix(prefix))).is_file(), requested)

	def test_play_and_download_targets_preserve_same_build_contract(self) -> None:
		page = self.pages["index.html"]
		self.assertGreaterEqual(sum(link.attrs.get("href") == "./play/" for link in page.all("a")), 3)
		links = {link.attrs["data-os"]: link for link in page.all("a", "dl")}
		self.assertEqual(set(links), {"windows", "linux"})
		for os, link in links.items():
			self.assertEqual(link.attrs["href"], f"downloads/ShottyPewPew2-{os}-x86_64.zip")
			self.assertTrue(any("data-bytes" in node.attrs for node in link.all()))
		manifest = json.loads((self.out / "downloads/manifest.json").read_text())
		self.assertEqual(manifest["version"], self.manual["game"]["version"])
		self.assertEqual(manifest["commit"], build_site.git_sha())
		self.assertIn("downloads/manifest.json", [link.attrs.get("href") for link in page.all("a")])

	def test_all_five_region_dossiers_are_readable_without_javascript(self) -> None:
		page = self.pages["index.html"]
		tabs, panels = page.all("a", "region-tab"), page.all("article", "region")
		self.assertEqual(len(tabs), len(self.manual["regions"]))
		self.assertEqual(len(panels), 5)
		for region, tab, panel in zip(self.manual["regions"], tabs, panels):
			self.assertNotIn("hidden", panel.attrs)
			self.assertEqual(tab.attrs["href"], "#" + panel.attrs["id"])
			self.assertIn(region["card_name"], panel.text)
			if not region["classified"]:
				for key in ("briefing", "tagline", "boss", "weak_point"):
					self.assertIn(region[key], panel.text)
				self.assertEqual(panel.all("img")[0].attrs["src"], region["preview"])

	def test_finale_stays_classified_in_homepage_copy_and_imagery(self) -> None:
		finale = self.manual["regions"][-1]
		panel = self.pages["index.html"].all("article", "region")[-1]
		self.assertIn(finale["lock_line"], panel.text)
		self.assertIn("CLASSIFIED", panel.text)
		self.assertFalse(panel.all("img"))
		for private in (finale["name"], finale["boss"], finale["briefing"], finale["tagline"]):
			self.assertNotIn(private, self.source["index.html"])
		cards = next(section for section in self.manual["sections"] if section["id"] == "builds")["cards"]
		public = {region["id"] for region in self.manual["regions"] if not region["classified"]}
		safe = {card["image"] for card in cards if card["capture"]["level"] in public}
		safe.update(region["preview"] for region in self.manual["regions"] if not region["classified"])
		# These existing captures were inspected; provenance is recorded in media/README.md.
		safe.update({"media/hero-poster.webp", "media/hero.mp4", "media/shot-title.webp", "media/og.png", "media/tunnel-poster.webp", "media/tunnel-showcase.mp4"})
		homepage = self.source["index.html"] + (self.out / "js/site.js").read_text()
		media = set(re.findall(r"media/[a-zA-Z0-9_./-]+\.(?:webp|png|mp4|webm)", homepage))
		self.assertTrue(media <= safe, "homepage media lacks non-finale provenance: " + repr(media - safe))

	def test_build_rejects_a_featured_capture_reassigned_to_the_finale(self) -> None:
		manual = copy.deepcopy(self.manual)
		cards = next(section for section in manual["sections"] if section["id"] == "builds")["cards"]
		next(card for card in cards if card["id"] == "sun_lance")["capture"]["level"] = manual["regions"][-1]["id"]
		with self.assertRaisesRegex(ValueError, "classified region"):
			build_site.featured_builds_html(manual)

	def test_hero_words_remain_separated_when_mobile_hides_the_line_break(self) -> None:
		tagline = self.pages["index.html"].all("p", "hero-tagline")[0]
		self.assertEqual(" ".join(tagline.text.split()), "Build a beautiful disaster.")

	def test_manual_filter_miss_keeps_recovery_visible_and_full_reset_restores_every_build(self) -> None:
		self.assertIsNotNone(shutil.which("node"), "Node is required to execute the shipped manual filter scripts")
		def serialize(node: Element) -> dict:
			return {"tag": node.tag, "attrs": node.attrs, "content": [serialize(child) if isinstance(child, Element) else child for child in node.children]}
		fixture = serialize(self.pages["manual.html"].all("main")[0])
		# A small DOM adapter supplies generated content and DOM/event primitives.
		# Filtering, recovery, counts and visibility come from the actual shipped JS.
		script = r'''
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
class Node {
  constructor(raw, parent = null) {
    this.tag = raw.tag; this.attrs = raw.attrs; this.parent = parent;
    this.hidden = "hidden" in this.attrs; this.value = ""; this.listeners = {};
    this.dataset = Object.fromEntries(Object.entries(this.attrs).filter(([k]) => k.startsWith("data-")).map(([k, v]) => [k.slice(5), v]));
    this.content = raw.content.map(item => typeof item === "string" ? item : new Node(item, this));
    this.children = this.content.filter(item => item instanceof Node);
  }
  get textContent() { return this.textOverride ?? this.content.map(item => typeof item === "string" ? item : item.textContent).join(""); }
  set textContent(text) { this.textOverride = text; }
  setAttribute(key, value) { this.attrs[key] = String(value); }
  getAttribute(key) { return this.attrs[key]; }
  focus() { this.focused = true; }
  addEventListener(type, callback) { (this.listeners[type] ||= []).push(callback); }
  dispatchEvent(event) { (this.listeners[event.type] || []).forEach(callback => callback(event)); }
  click() { this.dispatchEvent({ type: "click", target: this }); }
  simple(selector) {
    const attrs = [...selector.matchAll(/\[([^=\]]+)(?:="([^"]*)")?\]/g)];
    if (!attrs.every(([, key, value]) => value === undefined ? key in this.attrs : this.attrs[key] === value)) return false;
    selector = selector.replace(/\[[^\]]*\]/g, "");
    const tag = selector.match(/^[a-z]+/), id = selector.match(/#([\w-]+)/);
    return (!tag || this.tag === tag[0]) && (!id || this.attrs.id === id[1]) && [...selector.matchAll(/\.([\w-]+)/g)].every(([, cls]) => (this.attrs.class || "").split(/\s+/).includes(cls));
  }
  matches(selector) {
    return selector.split(",").some(part => {
      const chain = part.trim().split(/\s+/); let current = this;
      if (!current.simple(chain.pop())) return false;
      while (chain.length) {
        const ancestor = chain.pop(); current = current.parent;
        while (current && !current.simple(ancestor)) current = current.parent;
        if (!current) return false;
      }
      return true;
    });
  }
  querySelectorAll(selector) { return this.children.flatMap(child => [child, ...child.querySelectorAll("*")]).filter(child => child.matches(selector)); }
  querySelector(selector) { return this.querySelectorAll(selector)[0] || null; }
  getElementById(id) { return this.querySelector("#" + id); }
  visible() { return !this.hidden && (!this.parent || this.parent.visible()); }
}
const document = new Node(JSON.parse(fs.readFileSync(0, "utf8")));
const context = vm.createContext({ document, window: { location: { hash: "" }, addEventListener() {} }, Event: class { constructor(type) { this.type = type; } } });
for (const script of ["manual.js", "builds.js"]) vm.runInContext(fs.readFileSync(process.argv[1] + "/js/" + script, "utf8"), context);
const get = id => document.getElementById(id);
const cards = document.querySelectorAll(".build-card");
const chips = document.querySelectorAll(".build-chip");
const poison = chips.find(chip => chip.dataset.filter === "element:poison");
const all = chips.find(chip => chip.dataset.filter === "all");
const input = get("manual-search");
const visibleCards = () => cards.filter(card => card.visible()).length;
const query = text => { input.value = text; input.dispatchEvent({ type: "input" }); };
const thunderangCount = cards.filter(card => card.dataset.search.includes("thunderang")).length;
assert.ok(thunderangCount > 0);
assert.equal(visibleCards(), cards.length);
poison.click(); query("Thunderang");
assert.equal(visibleCards(), 0);
assert.equal(document.querySelector(".search-empty").visible(), true);
assert.equal(document.querySelector(".build-filters").visible(), true, "the applied category must stay reachable");
assert.ok(get("search-status").textContent.includes("Poison"));
assert.ok(get("build-filter-status").textContent.includes("0 builds shown"));
all.click();
assert.equal(input.value, "Thunderang", "changing category must retain the query");
assert.equal(visibleCards(), thunderangCount);
assert.equal(document.querySelector(".search-empty").visible(), false);
poison.click();
assert.equal(visibleCards(), 0);
get("search-reset").click();
assert.equal(input.value, "");
assert.equal(all.getAttribute("aria-pressed"), "true");
assert.equal(poison.getAttribute("aria-pressed"), "false");
assert.equal(visibleCards(), cards.length, "full reset must restore every build");
assert.ok(document.querySelectorAll(".manual-section").every(section => section.visible()));
query("no-such-field-guide-entry");
assert.equal(document.querySelector(".search-empty").visible(), true);
get("search-reset").click();
assert.equal(visibleCards(), cards.length);
'''
		result = subprocess.run(["node", "-e", script, str(self.out)], input=json.dumps(fixture), text=True, capture_output=True, timeout=30)
		self.assertEqual(result.returncode, 0, result.stderr)

	def test_featured_weapon_names_layers_and_captures_match_the_manual(self) -> None:
		cards = next(section for section in self.manual["sections"] if section["id"] == "builds")["cards"]
		by_name = {card["name"]: card for card in cards}
		features = self.pages["index.html"].all("article", "arsenal-feature")
		self.assertEqual(len(features), 3)
		for feature in features:
			card = by_name[feature.all("h3")[0].text]
			self.assertIn(card["tagline"], feature.text)
			self.assertEqual(feature.all("img")[0].attrs["src"], card["image"])
			self.assertEqual([item.text for item in feature.all("li")], [layer["name"] for layer in card["layers"]])

	def test_manual_preserves_every_generated_section_table_and_build(self) -> None:
		sections = self.pages["manual.html"].all("section", "manual-section")
		self.assertEqual([node.attrs["id"] for node in sections], [section["id"] for section in self.manual["sections"]])
		for section, node in zip(self.manual["sections"], sections):
			self.assertNotIn("hidden", node.attrs)
			self.assertEqual(len(node.all("tr")), sum(len(table["rows"]) + 1 for table in section.get("tables", [])))
			self.assertEqual(len(node.all("article", "build-card")), len(section.get("cards", [])))
			for row in node.all("tr"):
				if row.all("td"):
					self.assertTrue(row.attrs.get("data-search"), "row not indexed for search")
			for table in node.all("div", "table-scroll"):
				self.assertEqual(table.attrs.get("tabindex"), "0", "wide tables must scroll with keyboard")
				self.assertTrue(table.attrs.get("aria-label"))
				self.assertTrue(table.all("caption"))

	def test_media_has_static_fallbacks_and_no_unsolicited_playback(self) -> None:
		for page in self.pages.values():
			for image in page.all("img"):
				self.assertIn("alt", image.attrs)
				if image.attrs.get("id") == "build-lightbox-img":
					continue
				self.assertTrue(image.attrs.get("src"), "JS-only image")
				self.assertGreater(int(image.attrs["width"]), 0)
				self.assertGreater(int(image.attrs["height"]), 0)
			for video in page.all("video"):
				self.assertNotIn("autoplay", video.attrs)
				self.assertEqual(video.attrs.get("preload"), "none")
				self.assertTrue(video.attrs.get("aria-label"))
				if "hero-video" not in video.attrs.get("class", ""):
					self.assertIn("controls", video.attrs)
					self.assertTrue(video.attrs.get("poster"))

	def test_web_media_stays_under_25_mib(self) -> None:
		total = sum(path.stat().st_size for path in (self.out / "media").rglob("*") if path.is_file())
		self.assertLessEqual(total, 25 * 1024 * 1024)
		self.assertGreater((self.out / "media/tunnel-showcase.mp4").stat().st_size, 100000)

	def test_generated_copy_is_escaped_in_text_and_attributes(self) -> None:
		manual = copy.deepcopy(self.manual)
		payload = '\"><script>alert("unsafe")</script>&'
		manual["regions"][0]["card_name"] = payload
		manual["regions"][0]["briefing"] = payload
		doc = Document(build_site.region_html(manual)).root
		self.assertFalse(doc.all("script"))
		self.assertIn(payload, doc.text)
		self.assertIn(payload, doc.all("img")[0].attrs["alt"])

	def test_text_palette_meets_wcag_aa_contrast(self) -> None:
		css = (self.out / "css/site.css").read_text()
		palette = dict(re.findall(r"--([a-z]+):\s*(#[a-f0-9]{6})", css))
		def luminance(color: str) -> float:
			values = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
			linear = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in values]
			return sum(v * weight for v, weight in zip(linear, (.2126, .7152, .0722)))
		for foreground, background in (("paper", "ink"), ("lime", "ink"), ("cyan", "ink"), ("muted", "ink"), ("muted", "surface")):
			a, b = sorted((luminance(palette[foreground]), luminance(palette[background])))
			self.assertGreaterEqual((b + .05) / (a + .05), 4.5, (foreground, background))


if __name__ == "__main__":
	unittest.main()
