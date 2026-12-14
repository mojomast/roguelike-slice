#!/usr/bin/env python3
"""Builds gallery for the manual.

Named cards come from data/layers/combos. Layer sentences are the blurbs
LayerLibrary.describe returns. A loadout is a minimal cover of those layers
by gun binds, essence binds, mods, and the capsule ladder. `loadouts` is a
list so a later dual-weapon change can append a second ship without a new
schema. Wild cards are unnamed stacks of real layer ids.
"""

from __future__ import annotations

import argparse
import html
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from tres import load_tres, repo_root_from  # noqa: E402


def text(value) -> str:
	if value is None or isinstance(value, (dict, list)):
		return ""
	return str(value)


def and_join(parts: list[str]) -> str:
	if len(parts) == 1:
		return parts[0]
	if len(parts) == 2:
		return "%s and %s" % (parts[0], parts[1])
	return "%s, and %s" % (", ".join(parts[:-1]), parts[-1])


KIND_BY_INT = {0: "pattern", 1: "behavior", 2: "element", 3: "trigger"}
KIND_LABEL = {"pattern": "Pattern", "behavior": "Behavior", "element": "Element", "trigger": "Trigger"}
KIND_RANK = {"weapon": 0, "essence": 1, "mod": 2, "capsules": 3}
KIND_WORD = {"weapon": "gun", "essence": "essence", "mod": "mod", "capsules": "capsules"}
LEVELS = ["level_1", "level_2", "level_3", "level_4", "level_5"]

# Unnamed stacks. Every id must be a real layer. The capture script films these
# with --weave=<comma-separated ids> the same way it films a named combo.
WILD_STACKS = [
	{
		"id": "wild_orbit",
		"layers": ["orbit", "homing", "split", "burn", "poison", "explode"],
	},
	{
		"id": "wild_shatter",
		"layers": ["spread", "fork", "shock", "freeze", "lightning"],
	},
	{
		"id": "wild_siphon",
		"layers": ["mine", "leech", "bleed", "void", "explode"],
	},
	{
		"id": "wild_sepsis",
		"layers": ["wave", "poison", "bleed", "nova", "spawn"],
	},
]

# Two guns in the rack. `live` is the weave the run starts on. `parked` is the
# other slot. `swap` films the gold flash as the parked gun comes up.
DUAL_PAIRS = [
	{"id": "dual_sun_thunder", "live": "sun_lance", "parked": "thunderang", "swap": False},
	{"id": "dual_shatter_swap", "live": "shatterglass", "parked": "combustor", "swap": True},
	{"id": "dual_plague_plasma", "live": "plague_garden", "parked": "plasma_fan", "swap": False},
	{"id": "dual_glacier_swap", "live": "glacier_needle", "parked": "storm_mine", "swap": True},
	{"id": "dual_horizon_bloom", "live": "event_horizon", "parked": "void_bloom", "swap": False},
	{"id": "dual_carnival_sepsis", "live": "red_carnival", "parked": "sepsis_burst", "swap": False},
	{"id": "dual_orbit_shatter", "live": "orbit,homing,split,burn,poison,explode", "parked": "spread,fork,shock,freeze,lightning", "swap": True},
	{"id": "dual_leech_entropy", "live": "leech_mine", "parked": "entropy_wheel", "swap": False},
]


def esc(value) -> str:
	return html.escape("" if value is None else str(value), quote=True)


def _docs(root: Path, script_class: str) -> list[dict]:
	found = []
	for path in sorted((root / "data").rglob("*.tres")):
		doc = load_tres(path)
		if doc.get("script_class") == script_class:
			found.append(doc)
	return found


def _fields(doc: dict) -> dict:
	return doc.get("fields") or {}


def _ident(value) -> str:
	raw = text(value).lstrip("&")
	return raw


def _strings(value) -> list[str]:
	if value is None:
		return []
	if isinstance(value, str):
		raw = _ident(value)
		return [raw] if raw else []
	if isinstance(value, list):
		out = []
		for item in value:
			raw = _ident(item)
			if raw:
				out.append(raw)
		return out
	return []


def _kind(value) -> str:
	if isinstance(value, int):
		return KIND_BY_INT.get(value, "pattern")
	raw = _ident(value).lower()
	if raw in KIND_LABEL:
		return raw
	return "pattern"


def _const_strings(src: str, name: str) -> list[str]:
	# The typed array is `Array[StringName] = [ &"id", ... ]`. Skip the type
	# brackets and read the value list.
	match = re.search(r"const %s\b[^=]*=\s*\[(.*?)\]" % re.escape(name), src, re.S)
	if match is None:
		raise ValueError("missing %s" % name)
	return re.findall(r'&"([^"]+)"', match.group(1))


def _const_int(src: str, name: str) -> int:
	match = re.search(r"const %s := (\d+)" % re.escape(name), src)
	if match is None:
		raise ValueError("missing %s" % name)
	return int(match.group(1))


def _index(docs: list[dict]) -> dict[str, dict]:
	out = {}
	for doc in docs:
		fields = _fields(doc)
		ident = _ident(fields.get("id")) or Path(doc["path"]).stem
		out[ident] = fields
	return out


def _layer_record(ident: str, layers: dict[str, dict]) -> dict:
	fields = layers.get(ident)
	if fields is None:
		raise ValueError("unknown layer %s" % ident)
	kind = _kind(fields.get("kind"))
	return {
		"id": ident,
		"kind": kind,
		"kind_label": KIND_LABEL[kind],
		"name": text(fields.get("display_name")) or ident,
		"describe": text(fields.get("blurb")),
	}


def _bind_grants(fields: dict) -> list[str]:
	grants = []
	pattern = _ident(fields.get("pattern"))
	if pattern:
		grants.append(pattern)
	for key in ("behaviors", "elements", "triggers"):
		for ident in _strings(fields.get(key)):
			if ident not in grants:
				grants.append(ident)
	return grants


def _sources(root: Path, layers: dict[str, dict]) -> list[dict]:
	weapons = _index(_docs(root, "WeaponDef"))
	essences = _index(_docs(root, "EssenceDef"))
	upgrades = _index(_docs(root, "UpgradeDef"))
	sources = []
	for doc in _docs(root, "LayerBindDef"):
		fields = _fields(doc)
		ident = _ident(fields.get("id"))
		path = doc.get("path") or ""
		# Weapon binds and essence binds are the same resource. The folder
		# says which catalog the id belongs to, so arc the gun and arc the
		# essence both stay.
		if "/essence_binds/" in path:
			kind = "essence"
			name = text(essences.get(ident, {}).get("display_name")) or ident
		elif "/binds/" in path:
			kind = "weapon"
			name = text(weapons.get(ident, {}).get("display_name")) or ident
		else:
			continue
		grants = _bind_grants(fields)
		if not grants:
			continue
		sources.append({
			"key": "%s:%s" % (kind, ident),
			"kind": kind,
			"id": ident,
			"name": name,
			"grant_ids": grants,
			"note": "",
		})
	for fields in _index(_docs(root, "LayerModDef")).values():
		ident = _ident(fields.get("id"))
		grants = _strings(fields.get("grants"))
		if not grants:
			continue
		upgrade_id = _ident(fields.get("upgrade_id"))
		note = ""
		if upgrade_id:
			upgrade_name = text(upgrades.get(upgrade_id, {}).get("display_name")) or upgrade_id
			note = "Drafting %s slots this mod." % upgrade_name
		sources.append({
			"key": "mod:%s" % ident,
			"kind": "mod",
			"id": ident,
			"name": text(fields.get("display_name")) or ident,
			"grant_ids": grants,
			"note": note,
		})
	mods_src = (root / "src" / "weapons" / "layers" / "weave_mods.gd").read_text(encoding="utf-8")
	every = _const_int(mods_src, "CAPSULES_PER_LAYER")
	ladder = _const_strings(mods_src, "CAPSULE_LAYERS")
	for index, ident in enumerate(ladder, start=1):
		sources.append({
			"key": "capsules:%s" % ident,
			"kind": "capsules",
			"id": ident,
			"name": "Power capsules",
			"grant_ids": [ident],
			"note": "Every %dth capsule slots the next layer. %s is step %d of %d." % (
				every, layers[ident]["display_name"] if ident in layers else ident, index, len(ladder),
			),
		})
	return sources


def _cover(required: list[str], sources: list[dict]) -> tuple[list[dict], list[str]]:
	need = set(required)
	chosen = []
	used = set()
	while need:
		best = None
		best_key = None
		for source in sources:
			if source["key"] in used:
				continue
			hit = need.intersection(source["grant_ids"])
			if not hit:
				continue
			rank = (-len(hit), KIND_RANK[source["kind"]], len(source["grant_ids"]), source["id"])
			if best_key is None or rank < best_key:
				best = source
				best_key = rank
		if best is None:
			return chosen, sorted(need)
		used.add(best["key"])
		need -= set(best["grant_ids"])
		chosen.append(best)
	return chosen, []


def _piece(source: dict, layers: dict[str, dict]) -> dict:
	grants = []
	for ident in source["grant_ids"]:
		record = layers.get(ident)
		grants.append({
			"id": ident,
			"name": text(record.get("display_name")) if record else ident,
		})
	return {
		"kind": source["kind"],
		"kind_label": KIND_WORD[source["kind"]],
		"id": source["id"],
		"name": source["name"],
		"grants": grants,
		"note": source["note"],
	}


def _reactions_for(layer_ids: list[str], reactions: list[dict], layers: dict[str, dict]) -> list[dict]:
	elements = [ident for ident in layer_ids if _kind(_fields_of(layers, ident).get("kind")) == "element"]
	found = []
	for fields in reactions:
		pair = (_ident(fields.get("a")), _ident(fields.get("b")))
		if pair[0] in elements and pair[1] in elements:
			found.append({
				"id": _ident(fields.get("id")),
				"name": text(fields.get("display_name")),
				"describe": text(fields.get("blurb")),
				"a": pair[0],
				"b": pair[1],
			})
	found.sort(key=lambda item: item["id"])
	return found


def _fields_of(layers: dict[str, dict], ident: str) -> dict:
	return layers.get(ident) or {}


def _contained(layer_ids: list[str], combos: list[dict]) -> list[str]:
	have = set(layer_ids)
	names = []
	for fields in combos:
		need = _strings(fields.get("requires"))
		if need and set(need) <= have:
			names.append(text(fields.get("display_name")) or _ident(fields.get("id")))
	return names


def _loadout(required: list[str], sources: list[dict], layers: dict[str, dict]) -> dict:
	chosen, missing = _cover(required, sources)
	return {
		"slot": "primary",
		"pieces": [_piece(source, layers) for source in chosen],
		"missing": [
			{"id": ident, "name": text(_fields_of(layers, ident).get("display_name")) or ident}
			for ident in missing
		],
	}


def _capture(index: int, weave: str, levels: dict[str, str], parked: str = "", swap: bool = False) -> dict:
	level_id = LEVELS[index % len(LEVELS)]
	seed = 21 + index
	flags = "--autoplay --film --weave-live --level=%s --seed=%d --weave=%s" % (level_id, seed, weave)
	if parked:
		flags += " --parked=%s" % parked
	if swap:
		flags += " --swap"
	return {
		"level": level_id,
		"level_name": levels.get(level_id, level_id),
		"seed": seed,
		"weave": weave,
		"parked": parked,
		"swap": swap,
		"flags": flags,
	}


def _card(ident: str, name: str, tagline: str, kind: str, layer_ids: list[str], layers: dict[str, dict],
		reactions: list[dict], sources: list[dict], capture: dict, also: list[str]) -> dict:
	layer_rows = [_layer_record(layer_id, layers) for layer_id in layer_ids]
	reaction_rows = _reactions_for(layer_ids, reactions, layers)
	loadout = _loadout(layer_ids, sources, layers)
	filters = []
	for row in layer_rows:
		if row["kind"] in ("pattern", "element"):
			filters.append("%s:%s" % (row["kind"], row["id"]))
	return {
		"id": ident,
		"name": name,
		"tagline": tagline,
		"kind": kind,
		"image": "media/builds/%s.webp" % ident,
		"width": 1280,
		"height": 720,
		"layers": layer_rows,
		"reactions": reaction_rows,
		"loadouts": [loadout],
		"also_named": also,
		"filters": filters,
		"capture": capture,
		"parked_layers": [],
		"badge": "Named combo" if kind == "named" else "Unnamed stack",
	}


def _combo_fields(combos: list[dict], ident: str) -> dict | None:
	for fields in combos:
		if _ident(fields.get("id")) == ident:
			return fields
	return None


def _spec_layers(spec: str, combos: list[dict]) -> list[str]:
	if "," in spec:
		return [piece for piece in spec.split(",") if piece]
	fields = _combo_fields(combos, spec)
	if fields is None:
		raise ValueError("unknown weave %s" % spec)
	return _strings(fields.get("requires"))


def _spec_name(spec: str, combos: list[dict], layers: dict[str, dict], reactions: list[dict]) -> str:
	fields = None if "," in spec else _combo_fields(combos, spec)
	if fields is not None:
		return text(fields.get("display_name")) or spec
	ids = _spec_layers(spec, combos)
	return _wild_name(ids, layers, _reactions_for(ids, reactions, layers))


def _dual_card(pair: dict, index: int, combos: list[dict], layers: dict[str, dict],
		reactions: list[dict], sources: list[dict], level_names: dict[str, str]) -> dict:
	live_ids = _spec_layers(pair["live"], combos)
	parked_ids = _spec_layers(pair["parked"], combos)
	live_name = _spec_name(pair["live"], combos, layers, reactions)
	parked_name = _spec_name(pair["parked"], combos, layers, reactions)
	swap = bool(pair["swap"])
	# After a swap the parked gun is the one firing, so the card describes that frame.
	shown_ids = parked_ids if swap else live_ids
	dim_ids = live_ids if swap else parked_ids
	shown_name = parked_name if swap else live_name
	dim_name = live_name if swap else parked_name
	if swap:
		name = "Swap: %s" % shown_name
		tagline = "Tab brings %s up under the gold flash. Its weave is the ink on screen, and the first volley carries an element boost. %s stays parked." % (shown_name, dim_name)
		badge = "Dual rack · swap"
	else:
		name = "%s / %s" % (shown_name, dim_name)
		tagline = "%s is live. %s is parked on the other slot. Each gun keeps its own weave." % (shown_name, dim_name)
		badge = "Dual rack"
	card = _card(
		pair["id"],
		name,
		tagline,
		"dual",
		shown_ids,
		layers,
		reactions,
		sources,
		_capture(index, pair["live"], level_names, pair["parked"], swap),
		_contained(shown_ids, combos),
	)
	card["parked_layers"] = [_layer_record(layer_id, layers) for layer_id in dim_ids]
	card["badge"] = badge
	card["loadouts"] = [
		_loadout(shown_ids, sources, layers),
		_loadout(dim_ids, sources, layers),
	]
	card["loadouts"][0]["slot"] = "primary"
	card["loadouts"][1]["slot"] = "secondary"
	extra = _reactions_for(dim_ids, reactions, layers)
	seen = {row["id"] for row in card["reactions"]}
	for row in extra:
		if row["id"] not in seen:
			card["reactions"].append(row)
			seen.add(row["id"])
	card["filters"] = []
	for row in list(card["layers"]) + list(card["parked_layers"]):
		if row["kind"] in ("pattern", "element"):
			key = "%s:%s" % (row["kind"], row["id"])
			if key not in card["filters"]:
				card["filters"].append(key)
	return card


def _wild_name(layer_ids: list[str], layers: dict[str, dict], reaction_rows: list[dict]) -> str:
	pattern = ""
	for ident in layer_ids:
		if _kind(_fields_of(layers, ident).get("kind")) == "pattern":
			pattern = text(_fields_of(layers, ident).get("display_name")) or ident
			break
	if reaction_rows:
		return "Wild: %s %s" % (pattern, reaction_rows[0]["name"])
	return "Wild: %s mix" % pattern


def gallery(root: Path) -> dict:
	layers = _index(_docs(root, "LayerDef"))
	for ident, fields in layers.items():
		if not text(fields.get("blurb")):
			raise ValueError("layer %s has no blurb" % ident)
	combos = []
	for doc in _docs(root, "WeaveComboDef"):
		fields = _fields(doc)
		combos.append(fields)
	combos.sort(key=lambda fields: text(fields.get("display_name")).lower())
	reactions = [_fields(doc) for doc in _docs(root, "ReactionDef")]
	sources = _sources(root, layers)
	level_names = {}
	for fields in _index(_docs(root, "LevelDef")).values():
		level_names[_ident(fields.get("id"))] = text(fields.get("display_name"))
	cards = []
	for fields in combos:
		ident = _ident(fields.get("id"))
		requires = _strings(fields.get("requires"))
		cards.append(_card(
			ident,
			text(fields.get("display_name")) or ident,
			text(fields.get("tagline")),
			"named",
			requires,
			layers,
			reactions,
			sources,
			_capture(len(cards), ident, level_names),
			[],
		))
	for wild in WILD_STACKS:
		layer_ids = list(wild["layers"])
		reaction_rows = _reactions_for(layer_ids, reactions, layers)
		name = _wild_name(layer_ids, layers, reaction_rows)
		also = _contained(layer_ids, combos)
		tagline = "An unnamed stack. The shots still fire without a combo name."
		if also:
			tagline += " These layers also light %s." % and_join(also)
		cards.append(_card(
			wild["id"],
			name,
			tagline,
			"wild",
			layer_ids,
			layers,
			reactions,
			sources,
			_capture(len(cards), ",".join(layer_ids), level_names),
			also,
		))
	for pair in DUAL_PAIRS:
		cards.append(_dual_card(pair, len(cards), combos, layers, reactions, sources, level_names))
	filters = [{"id": "all", "label": "All"}]
	seen = set()
	pool = []
	for card in cards:
		rows = list(card["layers"]) + list(card.get("parked_layers") or [])
		for row in rows:
			if row["kind"] not in ("element", "pattern"):
				continue
			key = "%s:%s" % (row["kind"], row["id"])
			if key in seen:
				continue
			seen.add(key)
			pool.append((0 if row["kind"] == "element" else 1, row["name"].lower(), key, row["name"]))
	for _order, _sort, key, label in sorted(pool):
		filters.append({"id": key, "label": label})
	return {
		"id": "builds",
		"title": "Builds",
		"source": "data/layers, src/weapons/layers/layer_library.gd, src/weapons/layers/weave_mods.gd",
		"paragraphs": [
			"Each card is a woven weapon filmed with the autopilot, --weave-live, and --weave set to that combo or stack. The frame is the full 1280×720 HUD.",
			"Pattern, behavior, element and trigger lines are the blurbs LayerLibrary.describe reads. A reaction is the element pair on that stack. The loadout is one minimal cover from the gun binds, essence binds, mods, and the capsule ladder.",
			"A single gun has one loadout. A dual card appends the parked gun as slot secondary. Swap cards are filmed during the gold flash, after that parked gun comes up and its weave is the ink on screen.",
		],
		"filters": filters,
		"cards": cards,
	}


def shot_plan(root: Path) -> list[dict]:
	cards = gallery(root)["cards"]
	plan = []
	for card in cards:
		capture = card["capture"]
		plan.append({
			"id": card["id"],
			"weave": capture["weave"],
			"parked": capture.get("parked", ""),
			"swap": bool(capture.get("swap", False)),
			"level": capture["level"],
			"seed": capture["seed"],
			"out": "site/media/builds/%s.webp" % card["id"],
		})
	return plan


def _grant_names(piece: dict) -> str:
	return and_join([grant["name"] for grant in piece["grants"]])


def loadouts_html(loadouts: list[dict]) -> str:
	"""Render one or two ships. A second slot is labeled when it is present."""
	blocks = []
	several = len(loadouts) > 1
	for loadout in loadouts:
		slot = loadout.get("slot") or "primary"
		if several and slot == "secondary":
			heading = "Parked gun"
		elif several:
			heading = "Live gun"
		else:
			heading = "How to assemble"
		items = []
		for piece in loadout.get("pieces") or []:
			line = "%s (%s) grants %s." % (piece["name"], piece["kind_label"], _grant_names(piece))
			if piece.get("note"):
				line = "%s %s" % (line, piece["note"])
			items.append("<li>%s</li>" % esc(line))
		for missing in loadout.get("missing") or []:
			items.append("<li>%s is not granted by a gun, an essence, a mod, or the capsule ladder.</li>" % esc(missing["name"]))
		blocks.append("<h4>%s</h4><ul>%s</ul>" % (esc(heading), "".join(items)))
	return "".join(blocks)


def cards_html(section: dict) -> str:
	chips = []
	for item in section.get("filters") or []:
		pressed = "true" if item["id"] == "all" else "false"
		chips.append(
			'<button type="button" class="build-chip" data-filter="%s" aria-pressed="%s">%s</button>'
			% (esc(item["id"]), pressed, esc(item["label"]))
		)
	articles = []
	for card in section.get("cards") or []:
		def layer_items(rows: list[dict]) -> str:
			bits = []
			for row in rows:
				bits.append(
					"<li><span class=\"build-kind\">%s</span> <strong>%s</strong>. %s</li>"
					% (esc(row["kind_label"]), esc(row["name"]), esc(row["describe"]))
				)
			return "".join(bits)

		parked_rows = card.get("parked_layers") or []
		if parked_rows:
			layers_html = "<h4>Live</h4><ul class=\"build-layers\">%s</ul><h4>Parked</h4><ul class=\"build-layers\">%s</ul>" % (
				layer_items(card["layers"]), layer_items(parked_rows),
			)
		else:
			layers_html = "<ul class=\"build-layers\">%s</ul>" % layer_items(card["layers"])
		if card["reactions"]:
			reaction_bits = []
			for reaction in card["reactions"]:
				reaction_bits.append("<li><strong>%s</strong>. %s</li>" % (esc(reaction["name"]), esc(reaction["describe"])))
			label = "Reaction" if len(card["reactions"]) == 1 else "Reactions"
			reaction_html = "<h4>%s</h4><ul>%s</ul>" % (label, "".join(reaction_bits))
		else:
			reaction_html = "<h4>Reaction</h4><p>No pair reaction. This stack does not carry two elements that react.</p>"
		search = " ".join([
			card["name"],
			card["tagline"],
			" ".join(row["name"] for row in card["layers"]),
			" ".join(row["describe"] for row in card["layers"]),
			" ".join(row["name"] for row in card.get("parked_layers") or []),
			" ".join(row["describe"] for row in card.get("parked_layers") or []),
			" ".join(reaction["name"] for reaction in card["reactions"]),
			card["capture"]["level_name"],
		]).lower()
		caption = "%s in %s" % (card["name"], card["capture"]["level_name"])
		articles.append(
			"""<article class="build-card" data-filters="%s" data-search="%s">
<a class="build-shot" href="%s">
<img src="%s" width="%d" height="%d" alt="%s" loading="lazy">
</a>
<p class="eyebrow">%s · %s · seed %d</p>
<h3>%s</h3>
<p class="tagline">%s</p>
%s
<div class="build-reaction">%s</div>
<div class="build-loadouts">%s</div>
</article>"""
			% (
				esc(" ".join(card["filters"])),
				esc(search),
				esc(card["image"]),
				esc(card["image"]),
				int(card["width"]),
				int(card["height"]),
				esc(caption + ", full HUD"),
				esc(card["capture"]["level_name"]),
				esc(card.get("badge") or card["kind"]),
				int(card["capture"]["seed"]),
				esc(card["name"]),
				esc(card["tagline"]),
				layers_html,
				reaction_html,
				loadouts_html(card["loadouts"]),
			)
		)
	return (
		'<div class="build-filters" role="group" aria-label="Filter builds">%s</div>'
		'<p class="fine" id="build-filter-status" role="status"></p>'
		'<div class="build-gallery">%s</div>'
		% ("".join(chips), "".join(articles))
	)


def main() -> None:
	parser = argparse.ArgumentParser(description="Write the builds capture plan")
	parser.add_argument("--shots", type=Path, required=True)
	parser.add_argument("--root", type=Path, default=None)
	args = parser.parse_args()
	root = args.root or repo_root_from(Path(__file__).resolve())
	plan = shot_plan(root)
	args.shots.parent.mkdir(parents=True, exist_ok=True)
	args.shots.write_text(json.dumps(plan, indent=2) + "\n", encoding="utf-8")
	print("wrote %d shots to %s" % (len(plan), args.shots))


if __name__ == "__main__":
	main()
