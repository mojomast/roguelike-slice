#!/usr/bin/env python3
"""Build the Shotty Pew Pew 2 manual JSON from the repo's data and scripts.

Every name and number written into the JSON is read from a resource, a
const, or a comment block in this checkout. Run from anywhere:

    python3 tools/site/extract_data.py --out build/site/data/manual.json
"""

from __future__ import annotations

import argparse
import json
import re
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from tres import (
	ParseError,
	export_defaults,
	load_tres,
	parse_const,
	parse_enum,
	parse_literal,
	repo_root_from,
)


def read(path: Path) -> str:
	return path.read_text(encoding="utf-8")


def const(path: Path, name: str):
	return parse_const(read(path), name)


def enum_map(path: Path, name: str) -> dict[int, str]:
	return parse_enum(read(path), name)


def res_of(value) -> str:
	if isinstance(value, dict) and set(value.keys()) == {"res"}:
		return str(value["res"])
	return ""


def as_list(value) -> list:
	return value if isinstance(value, list) else []


def as_dict(value) -> dict:
	return value if isinstance(value, dict) else {}


def num(value, default=0):
	if isinstance(value, bool) or value is None:
		return default
	if isinstance(value, (int, float)):
		return value
	return default


def text(value) -> str:
	if value is None:
		return ""
	if isinstance(value, (dict, list)):
		return ""
	return str(value)


def pretty(ident: str) -> str:
	return ident.replace("_", " ").strip()


def godot_capitalize(value: str) -> str:
	words = pretty(value).lower().split(" ")
	return " ".join(word[:1].upper() + word[1:] for word in words if word)


def clip(value: str, max_chars: int) -> str:
	clean = value.strip()
	if len(clean) <= max_chars:
		return clean
	cut = clean[:max_chars]
	space = cut.rfind(" ")
	if space > max_chars // 2:
		cut = cut[:space]
	return cut


def and_join(parts: list[str]) -> str:
	if len(parts) == 1:
		return parts[0]
	if len(parts) == 2:
		return "%s and %s" % (parts[0], parts[1])
	return "%s, and %s" % (", ".join(parts[:-1]), parts[-1])


def part_name(ident: str) -> str:
	if ident.startswith("turret_"):
		return pretty(ident[len("turret_") :]) + " turret"
	if ident.startswith("gate_"):
		return pretty(ident[len("gate_") :]) + " gate"
	return pretty(ident)


def round_int(value) -> int:
	return int(round(float(value)))


def png_size(path: Path) -> tuple[int, int] | None:
	try:
		with path.open("rb") as handle:
			if handle.read(8) != b"\x89PNG\r\n\x1a\n":
				return None
			handle.read(4)
			if handle.read(4) != b"IHDR":
				return None
			width, height = struct.unpack(">II", handle.read(8))
	except OSError:
		return None
	return int(width), int(height)


class Manual:
	def __init__(self, root: Path) -> None:
		self.root = root
		self.src = root / "src"
		self.catalog: dict[str, dict] = {}
		self.by_class: dict[str, list[dict]] = {}
		self.sprites: dict[str, dict] = {}
		self._load()

	def _load(self) -> None:
		for path in sorted((self.root / "data").rglob("*.tres")):
			doc = load_tres(path)
			self.catalog[doc["path"]] = doc
			kind = doc.get("script_class") or ""
			self.by_class.setdefault(kind, []).append(doc)

	def doc(self, ref) -> dict | None:
		path = res_of(ref) if not isinstance(ref, str) else ref
		if not path:
			return None
		return self.catalog.get(path)

	def fields(self, ref) -> dict:
		doc = self.doc(ref)
		return doc["fields"] if doc else {}

	def display(self, ref, fallback: str = "") -> str:
		fields = self.fields(ref)
		name = text(fields.get("display_name")) or text(fields.get("id")) or text(fields.get("label"))
		if name:
			return name
		path = res_of(ref) if not isinstance(ref, str) else ref
		return Path(path).stem if path else fallback

	def merged(self, doc: dict, defaults: dict) -> dict:
		out = dict(defaults)
		for key, value in doc["fields"].items():
			if key in ("script", "_id"):
				continue
			out[key] = value
		return out

	def build(self) -> dict:
		game = self.game()
		sections = [
			self.controls(),
			self.core_loop(),
			self.stage_select(),
			self.difficulty(),
			self.weapons(),
			self.fusions(),
			self.builds(),
			self.enemies(),
			self.bosses(),
			self.hazards(),
			self.typing(),
			self.economy(),
			self.pickups(),
			self.upgrades(),
			self.scoring(),
			self.achievements(),
			self.settings(),
			self.balance(),
		]
		return {
			"game": game,
			"sections": sections,
			"regions": self.regions(),
			"credits": self.credits(),
		}

	def game(self) -> dict:
		project = read(self.root / "project.godot")
		name = re.search(r'config/name="([^"]+)"', project)
		version = re.search(r'config/version="([^"]+)"', project)
		readme = read(self.root / "README.md")
		pitch = re.search(r"\*\*(.+?)\*\*", readme, re.S)
		pin = read(self.root / "tools" / "godot_version.txt").strip()
		release = pin.split("-", 1)[0]
		if name is None or version is None or pitch is None or release.count(".") != 1:
			raise ParseError("project name, version, README pitch, or Godot pin is missing")
		return {
			"name": name.group(1),
			"version": version.group(1),
			"pitch": pitch.group(1).replace("\n", " ").strip(),
			"repo": "https://github.com/mojomast/roguelike-slice",
			"releases": "https://github.com/mojomast/roguelike-slice/releases",
			"license": "MIT",
			"engine": "Godot " + release,
			"engine_pin": pin,
		}

	def credits(self) -> dict:
		license_text = read(self.root / "LICENSE")
		copyright_line = ""
		for line in license_text.splitlines():
			if line.lower().startswith("copyright"):
				copyright_line = line.strip()
				break
		in_game = text(self.fields("res://data/ui/credits.tres").get("metadata/credits_text"))
		readme = read(self.root / "README.md")
		block = ""
		match = re.search(r"## Credits and license\n\n(.+?)(?:\n## |\Z)", readme, re.S)
		if match:
			block = match.group(1).strip()
		return {
			"copyright": copyright_line,
			"readme": block,
			"in_game": in_game.strip(),
			"sources": ["LICENSE", "README.md", "data/ui/credits.tres"],
		}

	def controls(self) -> dict:
		setup = read(self.src / "core" / "input_setup.gd")
		keys = parse_const(setup, "KEY_BINDINGS")
		buttons = parse_const(setup, "PAD_BUTTONS")
		axes = parse_const(setup, "PAD_AXES")
		labels = {
			"move_up": "Move up",
			"move_down": "Move down",
			"move_left": "Move left",
			"move_right": "Move right",
			"fire": "Fire",
			"power": "Buy the highlighted power-up",
			"dash": "Dash",
			"bomb": "Bomb",
			"parry": "Parry",
			"lock_on": "Lock-on",
			"charge": "Charge shot",
			"confirm": "Confirm",
			"restart": "Retry the seed",
			"pause": "Pause",
			"pick_1": "Draft card 1",
			"pick_2": "Draft card 2",
			"pick_3": "Draft card 3",
			"toggle_fullscreen": "Fullscreen",
			"toggle_film_mode": "Film mode",
			"skin_next": "Next art style",
			"skin_prev": "Previous art style",
			"toggle_crt": "CRT pass",
		}
		rows = []
		for action in keys:
			pad = [key_label(item) for item in as_list(buttons.get(action))]
			axis = axes.get(action)
			if isinstance(axis, list) and len(axis) == 2:
				pad.append(axis_label(str(axis[0]), float(axis[1])))
			rows.append({
				"action": action,
				"label": labels.get(action, action),
				"keyboard": ", ".join(key_label(item) for item in as_list(keys[action])),
				"gamepad": ", ".join(item for item in pad if item),
			})
		title_rows = title_keys(self.src)
		return {
			"id": "controls",
			"title": "Controls",
			"source": "src/core/input_setup.gd",
			"paragraphs": [
				"Gameplay bindings are registered in code by InputSetup. project.godot has no [input] section.",
				"Fire is auto-fire by default (Settings.DEFAULT_AUTO_FIRE). Charge and lock-on are holds: release to fire.",
				"Title-screen keys below are read from src/ui/run_options_panel.gd and src/ui/meta_shell.gd. They are not InputMap actions.",
			],
			"tables": [
				{
					"caption": "InputMap actions",
					"columns": [
						{"key": "label", "label": "Action"},
						{"key": "action", "label": "Action id"},
						{"key": "keyboard", "label": "Keyboard"},
						{"key": "gamepad", "label": "Gamepad"},
					],
					"rows": rows,
				},
				{
					"caption": "Title screen",
					"columns": [
						{"key": "label", "label": "Action"},
						{"key": "keyboard", "label": "Keyboard"},
						{"key": "gamepad", "label": "Gamepad"},
						{"key": "source", "label": "Source"},
					],
					"rows": title_rows,
				},
			],
		}

	def core_loop(self) -> dict:
		run = self.src / "core" / "run_state.gd"
		extend = self.src / "run" / "extend_rules.gd"
		cont = self.src / "run" / "continue_rules.gd"
		world = self.src / "core" / "game_world.gd"
		bonus = self.src / "run" / "bonus_stage_rules.gd"
		arcade = self.src / "run" / "run_arcade.gd"
		total = int(const(run, "TOTAL_SECTORS"))
		lives = int(const(run, "START_LIVES"))
		draft = int(const(run, "DRAFT_SIZE"))
		columns_raw = const(run, "MAP_COLUMNS")
		columns = total if columns_raw == "TOTAL_SECTORS" else int(columns_raw)
		min_nodes = int(const(run, "MIN_NODES_PER_COLUMN"))
		max_nodes = int(const(run, "MAX_NODES_PER_COLUMN"))
		choices = int(const(run, "ROUTE_CHOICES"))
		first = int(const(extend, "FIRST_AT"))
		every = int(const(extend, "EVERY_AT"))
		max_extends = int(const(extend, "MAX_EXTENDS"))
		max_lives = int(const(extend, "MAX_LIVES"))
		countdown = float(const(cont, "COUNTDOWN_S"))
		continue_lives = int(const(cont, "CONTINUE_LIVES"))
		max_continues = int(const(cont, "MAX_CONTINUES"))
		boss_limit = float(const(world, "BOSS_TIME_LIMIT"))
		rush = float(const(bonus, "DURATION_S"))
		medal_goal = int(const(bonus, "MEDAL_GOAL"))
		payout = int(const(bonus, "PAYOUT_MULT"))
		perfect = int(const(bonus, "PERFECT_BONUS"))
		objectives = int(const(arcade, "OBJECTIVE_COUNT"))
		labels = parse_const(read(arcade), "LABELS")
		routes = []
		for node in parse_const(read(run), "ROUTE_ARCHETYPES"):
			if not isinstance(node, dict):
				continue
			routes.append({
				"name": text(node.get("display_name")),
				"description": text(node.get("description")),
				"glyph": text(node.get("glyph")),
				"rank_delta": num(node.get("rank_delta")),
			})
		paragraphs = [
			"A run is %d sectors and starts with %d lives. After a sector the draft offers %d cards. The sector map has %d columns, %d to %d stops in a column, and %d route choices."
			% (total, lives, draft, columns, min_nodes, max_nodes, choices),
			"Score extends grant an extra life at %d points and then every %d, up to %d extends. Lives cap at %d. A threshold is consumed even when no life can be handed out."
			% (first, every, max_extends, max_lives),
			"Losing the last life opens a continue for %.0f seconds. Accepting restores %d lives. A run allows %d continues. Using one takes the run off the ranked board. A boss escape never offers a continue."
			% (countdown, continue_lives, max_continues),
			"An end boss that survives %.0f seconds warps out. The sector still clears and there is no boss bonus. If the final boss escapes, the run is lost."
			% boss_limit,
			"Once per run, a sector with no hits, or one where you collected %d medals, can open a %.0f second medal rush. Each collected medal point pays %d, and picking up every spawned medal adds %d."
			% (medal_goal, rush, payout, perfect),
			"Each sector draws %d side objectives. The authored labels are %s."
			% (objectives, "; ".join("%s (%s)" % (labels[key], key) for key in labels)),
			"Clearing sector %d wins. A human run then continues into endless waves until the ship is lost. Autoplay stops after the win unless --endless is set."
			% total,
		]
		return {
			"id": "loop",
			"title": "Core loop",
			"source": "src/core/run_state.gd",
			"paragraphs": paragraphs,
			"tables": [{
				"caption": "Route archetypes",
				"columns": [
					{"key": "glyph", "label": "Glyph"},
					{"key": "name", "label": "Route"},
					{"key": "description", "label": "Effect"},
					{"key": "rank_delta", "label": "Rank"},
				],
				"rows": routes,
			}],
		}

	def stage_select(self) -> dict:
		campaign = read(self.src / "levels" / "stage_campaign.gd")
		dossier = read(self.src / "levels" / "stage_dossier.gd")
		playable = int(parse_const(campaign, "PLAYABLE"))
		lock = str(parse_const(dossier, "LOCK_LINE"))
		classified = str(parse_const(dossier, "CLASSIFIED"))
		unknown = str(parse_const(dossier, "UNKNOWN"))
		threats = parse_const(dossier, "THREAT_LABELS")
		levels = self.levels()
		orders = []
		for start in range(1, playable + 1):
			orders.append({
				"start": start,
				"order": " → ".join(self.doc_name(level) for level in order_for(levels, start, playable)),
			})
		rows = []
		for level in levels:
			fields = level["fields"]
			stage = self.fields(fields.get("stage"))
			finale = level is levels[-1]
			rows.append({
				"order": self.level_order(fields),
				"region": classified if finale else self.doc_name(level),
				"data_name": self.doc_name(level),
				"selectable": "no" if finale else "yes",
				"threat": threats[self.level_order(fields)] if self.level_order(fields) < len(threats) else "",
				"mid_boss": self.display(stage.get("mid_boss")),
				"boss": self.display(stage.get("boss")),
				"duration_s": num(stage.get("duration")),
				"card": lock if finale else "",
			})
		comment = comment_above(campaign, "score_is_ranked")
		return {
			"id": "stages",
			"title": "Stage select and run order",
			"source": "src/levels/stage_campaign.gd",
			"paragraphs": [
				"Stage select can launch the first %d regions. The last level's card is not selectable. It reads %s, with the line \"%s\". Hidden fields on that card use %s."
				% (playable, classified, lock, unknown),
				"A run that starts at region N rotates the first %d levels and always plays the finale last. --level= is a different switch: it shifts the library and then repeats the last level."
				% playable,
				comment,
			],
			"tables": [
				{
					"caption": "Regions",
					"columns": [
						{"key": "order", "label": "#"},
						{"key": "region", "label": "Stage select"},
						{"key": "data_name", "label": "Level data"},
						{"key": "selectable", "label": "Selectable"},
						{"key": "threat", "label": "Threat"},
						{"key": "mid_boss", "label": "Mid-boss"},
						{"key": "boss", "label": "End boss"},
						{"key": "duration_s", "label": "Wave clock (s)"},
					],
					"rows": rows,
				},
				{
					"caption": "Run order from each start",
					"columns": [
						{"key": "start", "label": "Start region"},
						{"key": "order", "label": "Sectors"},
					],
					"rows": orders,
				},
			],
		}

	def level_order(self, fields: dict) -> int:
		if not hasattr(self, "_order_default"):
			self._order_default = int(num(export_defaults(read(self.src / "levels" / "level_def.gd")).get("order"), 1))
		if fields.get("order") is None:
			return self._order_default
		return int(num(fields.get("order"), self._order_default))

	def doc_name(self, doc: dict) -> str:
		fields = doc.get("fields", {})
		return text(fields.get("display_name")) or text(fields.get("id"))

	def levels(self) -> list[dict]:
		docs = [doc for doc in self.by_class.get("LevelDef", []) if text(doc["fields"].get("id")).startswith("level_")]

		def sort_key(doc: dict) -> tuple:
			return (self.level_order(doc["fields"]), text(doc["fields"].get("id")))

		return sorted(docs, key=sort_key)

	def regions(self) -> list[dict]:
		brief = read(self.src / "levels" / "stage_briefing.gd")
		taglines = parse_const(brief, "TAGLINES")
		bodies = parse_const(brief, "BODIES")
		dossier = read(self.src / "levels" / "stage_dossier.gd")
		classified = str(parse_const(dossier, "CLASSIFIED"))
		lock = str(parse_const(dossier, "LOCK_LINE"))
		cards = []
		levels = self.levels()
		for index, level in enumerate(levels):
			fields = level["fields"]
			level_id = text(fields.get("id"))
			finale = index == len(levels) - 1
			stage = self.fields(fields.get("stage"))
			boss = self.fields(stage.get("boss"))
			cards.append({
				"id": level_id,
				"order": self.level_order(fields),
				"name": self.doc_name(level),
				"card_name": classified if finale else self.doc_name(level),
				"classified": finale,
				"lock_line": lock if finale else "",
				"tagline": text(taglines.get(level_id)),
				"briefing": text(bodies.get(level_id)),
				"boss": text(boss.get("display_name")),
				"boss_line": boss_line(boss),
				"weak_point": weak_line(boss),
				"preview": "media/regions/%s.webp" % level_id,
				"art": self.display(fields.get("art")),
			})
		return cards

	def difficulty(self) -> dict:
		path = self.src / "core" / "difficulty_level.gd"
		text_src = read(path)
		labels = parse_const(text_src, "LABELS")
		columns = [
			("bullet_speed", "BULLET_SPEED", "Enemy bullet speed"),
			("fire_rate", "FIRE_RATE", "Enemy fire rate and spawn clock"),
			("damage_taken", "DAMAGE_TAKEN", "Life fraction one hit removes"),
			("extra_lives", "EXTRA_LIVES", "Lives added at start"),
			("invuln_scale", "INVULN_SCALE", "Respawn invulnerability scale"),
			("telegraph_bias", "TELEGRAPH_BIAS", "Telegraph planner bias"),
			("telegraph_scale", "TELEGRAPH_SCALE", "Boss telegraph scale"),
			("scrap_mult", "SCRAP_MULT", "Scrap gained"),
			("bonus_continues", "BONUS_CONTINUES", "Continues added"),
		]
		series = {key: parse_const(text_src, const_name) for key, const_name, _label in columns}
		rows = []
		for index, label in enumerate(labels):
			row = {"mode": label}
			for key, _const_name, _label in columns:
				row[key] = series[key][index]
			row["ranked"] = "yes" if index >= 2 else "no"
			rows.append(row)
		pressure_rows = []
		for doc in sorted(self.by_class.get("UpgradeDef", []), key=lambda item: item["path"]):
			if "/data/pressure/" not in doc["path"]:
				continue
			fields = doc["fields"]
			pressure_rows.append({
				"name": text(fields.get("display_name")),
				"description": text(fields.get("description")),
				"effects": format_effects(fields.get("effects")),
			})
		max_pressure = int(const(self.src / "core" / "run_options.gd", "MAX_PRESSURE"))
		return {
			"id": "difficulty",
			"title": "Difficulty",
			"source": "src/core/difficulty_level.gd",
			"paragraphs": [
				"Normal is the identity: every multiplier is 1 and the run stays on the ranked boards. Story and Easy are casual. They are marked on the results screen and kept off the ranked and daily boards.",
				"Pew Pressure is a separate ladder of 0 through %d. Each step adds the upgrade in data/pressure/, and the next step unlocks after the previous one has been cleared. The Daily Run and Type Pew play at Pressure 0."
				% max_pressure,
				"Hard stacks with Pew Pressure. Difficulty is stored in settings and applies the next time a run starts.",
			],
			"tables": [
				{
					"caption": "Difficulty modes",
					"columns": [{"key": "mode", "label": "Mode"}, {"key": "ranked", "label": "Ranked"}]
					+ [{"key": key, "label": label} for key, _name, label in columns],
					"rows": rows,
				},
				{
					"caption": "Pew Pressure steps",
					"columns": [
						{"key": "name", "label": "Step"},
						{"key": "description", "label": "Description"},
						{"key": "effects", "label": "Effects"},
					],
					"rows": pressure_rows,
				},
			],
		}

	def weapons(self) -> dict:
		defaults = export_defaults(read(self.src / "weapons" / "weapon_def.gd"))
		kinds = enum_map(self.src / "weapons" / "weapon_def.gd", "Kind")
		rows = []
		for doc in sorted(self.by_class.get("WeaponDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = self.merged(doc, defaults)
			kind = kinds.get(int(num(fields.get("kind"))), str(fields.get("kind")))
			rows.append({
				"name": text(fields.get("display_name")) or text(fields.get("id")),
				"id": text(fields.get("id")),
				"kind": kind,
				"damage": num(fields.get("damage")),
				"cooldown_s": num(fields.get("cooldown")),
				"essence": text(fields.get("essence")),
				"options_fire": "yes" if fields.get("options_fire") else "no",
				"charge_s": num(fields.get("charge_time")),
				"notes": weapon_notes(fields, kind),
			})
		bars = []
		for doc in sorted(self.by_class.get("PowerBarDef", []), key=lambda item: item["path"]):
			fields = doc["fields"]
			slots = []
			for slot in as_list(fields.get("slots")):
				if isinstance(slot, dict):
					slots.append(text(slot.get("label")) or text(slot.get("id")))
			name = text(fields.get("display_name")) or Path(doc["path"]).stem
			bars.append({
				"name": name,
				"id": text(fields.get("id")) or Path(doc["path"]).stem,
				"slots": " · ".join(slots),
				"description": text(fields.get("description")),
			})
		loadouts = []
		meta = read(self.src / "run" / "meta_group.gd")
		local_arrays = {}
		for found in re.finditer(r"var (\w+)(?::[^=]+)?=\s*(\[[^\]]*\])", meta):
			value, _end = parse_literal(found.group(2))
			local_arrays[found.group(1)] = value
		for match in re.finditer(r'presets\.save_preset\("([^"]+)",\s*', meta):
			body, _end = parse_literal(meta, match.end())
			if not isinstance(body, dict):
				continue
			weapon_id = text(body.get("weapon"))
			weapon_name = weapon_id
			for row in rows:
				if row["id"] == weapon_id:
					weapon_name = row["name"]
			mods_value = body.get("modifiers")
			if isinstance(mods_value, str):
				mods_value = local_arrays.get(mods_value, [])
			mods = ", ".join(text(item) for item in as_list(mods_value)) or "—"
			loadouts.append({
				"name": match.group(1),
				"ship": text(body.get("ship")),
				"weapon": weapon_name,
				"options": num(body.get("options")),
				"modifiers": mods,
			})
		return {
			"id": "weapons",
			"title": "Weapons",
			"source": "data/weapons/",
			"paragraphs": [
				"Damage is per hit for projectile, rail, chain and missile weapons, and per second for a beam. Cooldown is the seconds between shots. A charge time of 0 means the weapon has no held charge.",
				"Options copy the weapon when options_fire is yes. The essence is what the gun adds to the Fusion Core when a later gun replaces it.",
				"The title cycles the starting loadouts seeded in MetaGroup._seed_builtins.",
			],
			"tables": [
				{
					"caption": "Weapons",
					"columns": [
						{"key": "name", "label": "Weapon"},
						{"key": "kind", "label": "Kind"},
						{"key": "damage", "label": "Damage"},
						{"key": "cooldown_s", "label": "Cooldown (s)"},
						{"key": "essence", "label": "Essence"},
						{"key": "options_fire", "label": "Options fire"},
						{"key": "charge_s", "label": "Charge (s)"},
						{"key": "notes", "label": "Notes"},
					],
					"rows": rows,
				},
				{
					"caption": "Power bars",
					"columns": [
						{"key": "name", "label": "Deck"},
						{"key": "slots", "label": "Slots"},
						{"key": "description", "label": "Description"},
					],
					"rows": bars,
				},
				{
					"caption": "Starting loadouts",
					"columns": [
						{"key": "name", "label": "Loadout"},
						{"key": "ship", "label": "Ship id"},
						{"key": "weapon", "label": "Weapon"},
						{"key": "options", "label": "Options"},
						{"key": "modifiers", "label": "Modifiers"},
					],
					"rows": loadouts,
				},
			],
		}

	def fusions(self) -> dict:
		payloads = enum_map(self.src / "weapons" / "fusion" / "essence_def.gd", "Payload")
		essences = []
		for doc in sorted(self.by_class.get("EssenceDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = doc["fields"]
			essences.append({
				"name": text(fields.get("display_name")),
				"id": text(fields.get("id")),
				"glyph": text(fields.get("glyph")),
				"blurb": text(fields.get("blurb")),
				"payload": payloads.get(int(num(fields.get("payload"))), ""),
				"damage_scale": num(fields.get("damage_scale")),
				"count": num(fields.get("count")),
				"reach": num(fields.get("reach")),
				"every": num(fields.get("every")),
			})
		recipes = []
		for doc in sorted(self.by_class.get("FusionRecipeDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = doc["fields"]
			recipes.append({
				"name": text(fields.get("display_name")),
				"tagline": text(fields.get("tagline")),
				"requires": " + ".join(text(item) for item in as_list(fields.get("requires"))),
				"potency": num(fields.get("potency_mult"), 1),
				"fire_rate": num(fields.get("fire_rate_mult"), 1),
				"recursion": num(fields.get("recursion")),
				"overload": "yes" if fields.get("overload") else "no",
			})
		return {
			"id": "fusions",
			"title": "Fusion Core",
			"source": "data/fusion/",
			"paragraphs": [
				"A weapon that is powered past is not discarded. Its essence stays on the Fusion Core and rides on later hits. A recipe ignites when the core holds every essence in its requires list. Repeat an id in that list to require two copies.",
				"Potency multiplies payload damage. Fire rate divides the active gun's cooldown. Recursion is how many times a payload hit may trigger payloads again.",
			],
			"tables": [
				{
					"caption": "Essences",
					"columns": [
						{"key": "name", "label": "Essence"},
						{"key": "glyph", "label": "Glyph"},
						{"key": "payload", "label": "Payload"},
						{"key": "blurb", "label": "On hit"},
						{"key": "damage_scale", "label": "Damage scale"},
						{"key": "count", "label": "Count"},
						{"key": "reach", "label": "Reach"},
						{"key": "every", "label": "Every"},
					],
					"rows": essences,
				},
				{
					"caption": "Recipes",
					"columns": [
						{"key": "name", "label": "Recipe"},
						{"key": "requires", "label": "Requires"},
						{"key": "tagline", "label": "Tagline"},
						{"key": "potency", "label": "Potency"},
						{"key": "fire_rate", "label": "Fire rate"},
						{"key": "recursion", "label": "Recursion"},
						{"key": "overload", "label": "Overload"},
					],
					"rows": recipes,
				},
			],
		}

	def builds(self) -> dict:
		from builds import gallery
		return gallery(self.root)

	def enemies(self) -> dict:
		defaults = export_defaults(read(self.src / "enemies" / "enemy_def.gd"))
		moves = enum_map(self.src / "components" / "move_def.gd", "Kind")
		placed = self.placements()
		rows = []
		for doc in sorted(self.by_class.get("EnemyDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = self.merged(doc, defaults)
			move = as_dict(fields.get("move"))
			move_kind = moves.get(int(num(move.get("kind"))), "") if move else ""
			patterns = [Path(res_of(item)).stem for item in as_list(fields.get("patterns")) if res_of(item)]
			sprite_key = text(fields.get("sprite_key"))
			rows.append({
				"name": text(fields.get("display_name")) or godot_capitalize(text(fields.get("id"))),
				"id": text(fields.get("id")),
				"hp": num(fields.get("hp")),
				"points": num(fields.get("points")),
				"behavior": text(fields.get("behavior_id")) or "—",
				"move": move_kind or "—",
				"fire_s": num(fields.get("fire_interval")),
				"telegraph_s": num(fields.get("telegraph")),
				"shield_deg": num(fields.get("front_shield_arc")),
				"note": tactical(fields, self),
				"patterns": ", ".join(patterns) or "—",
				"regions": ", ".join(placed.get(doc["path"], [])) or "—",
				"sprite": self.sprite_for(sprite_key, placed.get(doc["path"], [])),
			})
		return {
			"id": "enemies",
			"title": "Enemies",
			"source": "data/enemies/",
			"paragraphs": [
				"Notes use the same phrases as StageRecon._tactical: behavior id, front shield, spawner, and death-spawn count. Pattern names are the pattern resource ids. Regions are the levels whose stage or track waves spawn that enemy.",
			],
			"tables": [{
				"caption": "Enemies",
				"columns": [
					{"key": "sprite", "label": "Sprite", "sprite": True},
					{"key": "name", "label": "Enemy"},
					{"key": "hp", "label": "HP"},
					{"key": "points", "label": "Points"},
					{"key": "behavior", "label": "Behavior"},
					{"key": "move", "label": "Move"},
					{"key": "fire_s", "label": "Fire (s)"},
					{"key": "shield_deg", "label": "Front shield (°)"},
					{"key": "note", "label": "Note"},
					{"key": "regions", "label": "Regions"},
				],
				"rows": rows,
			}],
		}

	def bosses(self) -> dict:
		rows = []
		for doc in sorted(self.by_class.get("BossDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = doc["fields"]
			phases = []
			for phase in as_list(fields.get("phases")):
				if not isinstance(phase, dict):
					continue
				patterns = [Path(res_of(item)).stem for item in as_list(phase.get("patterns")) if res_of(item)]
				bit = text(phase.get("display_name")) or "Phase"
				bit += " at ≤%s HP" % num(phase.get("starts_below"), 1)
				bit += ", fire %ss" % num(phase.get("fire_interval"))
				if num(phase.get("telegraph")):
					bit += ", telegraph %ss" % num(phase.get("telegraph"))
				if num(phase.get("beam_interval")):
					bit += ", beam every %ss" % num(phase.get("beam_interval"))
				if patterns:
					bit += " (" + ", ".join(patterns) + ")"
				phases.append(bit)
			parts = []
			for part in as_list(fields.get("parts")):
				if isinstance(part, dict):
					parts.append("%s HP %s%s" % (
						part_name(text(part.get("id"))),
						num(part.get("hp")),
						", opens core" if part.get("exposes_core") else "",
					))
			rows.append({
				"name": text(fields.get("display_name")) or text(fields.get("id")),
				"id": text(fields.get("id")),
				"hp": num(fields.get("hp")),
				"points": num(fields.get("points")),
				"core": num(fields.get("core_damage_mult"), 1),
				"weak": weak_line(fields),
				"phases": " · ".join(phases) or "—",
				"parts": "; ".join(parts) or "—",
				"sprite": self.sprite_for(text(fields.get("sprite_key")), []),
			})
		return {
			"id": "bosses",
			"title": "Bosses",
			"source": "data/bosses/",
			"paragraphs": [
				"Phase rows are the BossPhaseDef entries on that boss. A phase starts when the remaining HP fraction drops to starts_below. The weak-point line is StageDossier._weak_line.",
				"GameWorld.BOSS_TIME_LIMIT is 75 seconds. Past that the boss warps out.",
			],
			"tables": [{
				"caption": "Bosses",
				"columns": [
					{"key": "sprite", "label": "Sprite", "sprite": True},
					{"key": "name", "label": "Boss"},
					{"key": "hp", "label": "HP"},
					{"key": "points", "label": "Points"},
					{"key": "weak", "label": "Weak point"},
					{"key": "parts", "label": "Parts"},
					{"key": "phases", "label": "Phases"},
				],
				"rows": rows,
			}],
		}

	def hazards(self) -> dict:
		rows = []
		for level in self.levels():
			fields = level["fields"]
			stage = self.fields(fields.get("stage"))
			track = self.doc(fields.get("track"))
			for piece in set_pieces(track):
				rows.append({
					"region": self.doc_name(level),
					"segment": piece["segment"],
					"id": piece["id"],
					"label": piece["label"] or "—",
					"event": piece["event"] or "—",
					"enemy": self.display(piece["enemy"]) if piece["enemy"] else "—",
				})
		if not rows:
			rows.append({"region": "—", "segment": "—", "id": "—", "label": "No set pieces in the track resources.", "event": "—", "enemy": "—"})
		return {
			"id": "hazards",
			"title": "Hazards and set pieces",
			"source": "data/levels/tracks/",
			"paragraphs": [
				"Set pieces are decorations and triggers on a level track. They do not collide; the segment terrain is what is solid. A piece can spawn an enemy, play a VFX id, or emit a track event when it reaches the screen.",
				"Iron Lattice has no track resource, so it has no set-piece rows. Its hazards are the enemies and the mid-boss on the stage timeline.",
			],
			"tables": [{
				"caption": "Set pieces",
				"columns": [
					{"key": "region", "label": "Region"},
					{"key": "segment", "label": "Segment"},
					{"key": "id", "label": "Id"},
					{"key": "label", "label": "Label"},
					{"key": "event", "label": "Event"},
					{"key": "enemy", "label": "Spawn"},
				],
				"rows": rows,
			}],
		}

	def typing(self) -> dict:
		triggers = enum_map(self.src / "typing" / "typing_segment_def.gd", "Trigger")
		approaches = enum_map(self.src / "typing" / "typing_segment_def.gd", "Approach")
		mistakes = enum_map(self.src / "typing" / "typing_difficulty_def.gd", "MistakeRule")
		segments = []
		for doc in sorted(self.by_class.get("TypingSegmentDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = doc["fields"]
			roster = [self.display(item) for item in as_list(fields.get("roster"))]
			segments.append({
				"id": text(fields.get("id")),
				"trigger": triggers.get(int(num(fields.get("trigger"))), ""),
				"at_s": num(fields.get("at_time")),
				"phase": num(fields.get("phase_index")),
				"duration_s": num(fields.get("duration")),
				"approach": approaches.get(int(num(fields.get("approach"))), ""),
				"bank": self.display(fields.get("word_bank")),
				"live": num(fields.get("max_live_words")),
				"glyph_rate": num(fields.get("glyph_shot_rate")),
				"roster": ", ".join(roster) or "—",
			})
		diffs = []
		for doc in sorted(self.by_class.get("TypingDifficultyDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = doc["fields"]
			diffs.append({
				"name": text(fields.get("display_name")),
				"words": "%s–%s" % (num(fields.get("min_word_len")), num(fields.get("max_word_len"))),
				"phrase": "%s–%s" % (num(fields.get("phrase_min_words")), num(fields.get("phrase_max_words"))),
				"wpm": num(fields.get("target_wpm")),
				"mistake": mistakes.get(int(num(fields.get("mistake_rule"))), ""),
				"case": "yes" if fields.get("case_sensitive") else "no",
				"any_key": "yes" if fields.get("any_key_counts") else "no",
				"speed": num(fields.get("approach_speed_mult"), 1),
			})
		banks = []
		for doc in sorted(self.by_class.get("WordBankDef", []), key=lambda item: text(item["fields"].get("id"))):
			fields = doc["fields"]
			banks.append({
				"id": text(fields.get("id")),
				"theme": text(fields.get("theme")),
				"words": len(as_list(fields.get("words"))),
				"phrases": len(as_list(fields.get("phrases"))),
			})
		return {
			"id": "typing",
			"title": "Typing segments",
			"source": "data/typing/",
			"paragraphs": [
				"A TIME segment starts at_s seconds into its owner and needs a roster. MID_BOSS_PHASE and BOSS_PHASE open on a boss phase index. Approach is how the words are laid out: lanes, lattice, veins, panels or hex.",
				"Settings can turn segments off and change difficulty, approach speed (0.5× to 1.5×) and text size (1.0× to 1.5×). Type Pew plays a whole level as typing. Word lists live in the bank resources; the table counts them.",
			],
			"tables": [
				{
					"caption": "Segments",
					"columns": [
						{"key": "id", "label": "Segment"},
						{"key": "trigger", "label": "Trigger"},
						{"key": "at_s", "label": "At (s)"},
						{"key": "duration_s", "label": "Duration (s)"},
						{"key": "approach", "label": "Approach"},
						{"key": "bank", "label": "Bank"},
						{"key": "live", "label": "Live words"},
						{"key": "glyph_rate", "label": "Glyph shots/s"},
						{"key": "roster", "label": "Roster"},
					],
					"rows": segments,
				},
				{
					"caption": "Typing difficulty",
					"columns": [
						{"key": "name", "label": "Difficulty"},
						{"key": "words", "label": "Word length"},
						{"key": "phrase", "label": "Phrase words"},
						{"key": "wpm", "label": "Target WPM"},
						{"key": "mistake", "label": "Mistake"},
						{"key": "case", "label": "Case sensitive"},
						{"key": "any_key", "label": "Any key counts"},
						{"key": "speed", "label": "Approach speed"},
					],
					"rows": diffs,
				},
				{
					"caption": "Word banks",
					"columns": [
						{"key": "id", "label": "Bank"},
						{"key": "theme", "label": "Theme"},
						{"key": "words", "label": "Words"},
						{"key": "phrases", "label": "Phrases"},
					],
					"rows": banks,
				},
			],
		}

	def economy(self) -> dict:
		path = self.src / "run" / "scrap_economy.gd"
		prices = parse_const(read(path), "PRICE_TABLE")
		multipliers = parse_const(read(path), "SECTOR_PRICE_MULTIPLIERS")
		step = float(const(path, "SECTOR_MULTIPLIER_STEP"))
		reroll = int(const(path, "REROLL_BASE_COST"))
		reroll_step = int(const(path, "REROLL_STEP"))
		refund = float(const(path, "REFUND_RATE"))
		rows = []
		for index, mult in enumerate(multipliers):
			row = {"sector": index + 1, "multiplier": mult}
			for rarity, base in prices.items():
				row[rarity] = int(round(int(base) * float(mult)))
			rows.append(row)
		return {
			"id": "economy",
			"title": "Shop and economy",
			"source": "src/run/scrap_economy.gd",
			"paragraphs": [
				"Scrap prices start at %s. Sectors use the multiplier curve %s, then keep climbing by %s per sector past the table."
				% (", ".join("%s %s" % (key, prices[key]) for key in prices), ", ".join(str(item) for item in multipliers), step),
				"A reroll costs %d scrap plus %d for each reroll already used in that shop. Selling a card returns %s of the scrap paid, rounded down."
				% (reroll, reroll_step, refund),
				"Between sectors a stop can be a shop, elite salvage, a boon, or a rest that gives an extra ship. Relic slots and tag synergies are upgrade cards with those tags. Story and Easy multiply scrap gained by their scrap_mult; Hard multiplies by its own.",
			],
			"tables": [{
				"caption": "Shop price by sector (rounded)",
				"columns": [{"key": "sector", "label": "Sector"}, {"key": "multiplier", "label": "Multiplier"}]
				+ [{"key": key, "label": key} for key in prices],
				"rows": rows,
			}],
		}

	def pickups(self) -> dict:
		field = read(self.src / "pickups" / "pickup_field.gd")
		medal = read(self.src / "pickups" / "medal_chain.gd")
		values = parse_const(medal, "values") if False else None
		# The chain default is an @export, not a const.
		defaults = export_defaults(medal)
		chain = defaults.get("values")
		rows = [
			{"id": "capsule", "note": "Walks the power-bar cursor. DropTable's default pickup id."},
			{"id": "medal", "note": "Chain values %s. Missing a medal restarts the chain at the first value." % chain},
			{"id": "bomb", "note": "Pickup id bomb. Art key pickup_bomb."},
			{"id": "essence_<id>", "note": "Elite orb. Drifts slower than capsules and is pulled in from at least %s px." % int(const(self.src / "pickups" / "pickup_field.gd", "ORB_MAGNET"))},
		]
		# Touch the file so a missing const fails the build.
		const(self.src / "pickups" / "pickup_field.gd", "MEDAL_ID")
		del field, values
		return {
			"id": "pickups",
			"title": "Pickups",
			"source": "src/pickups/pickup_field.gd",
			"paragraphs": [
				"Capsules drift with the scroll and are collected by touching the ship. A magnet rule can only pull them faster than %s px/s, never slower."
				% int(const(self.src / "pickups" / "pickup_field.gd", "PULL_FLOOR")),
				"DropTable rolls medal_chance first, then chance plus the rule bonus, then one weighted pickup id. The default table drops a capsule.",
			],
			"tables": [{
				"caption": "Pickup ids",
				"columns": [
					{"key": "id", "label": "Id"},
					{"key": "note", "label": "Rule"},
				],
				"rows": rows,
			}],
		}

	def upgrades(self) -> dict:
		rarities = enum_map(self.src / "upgrades" / "upgrade_def.gd", "Rarity")
		rows = []
		for doc in sorted(self.by_class.get("UpgradeDef", []), key=lambda item: text(item["fields"].get("id"))):
			if "/data/pressure/" in doc["path"]:
				continue
			fields = doc["fields"]
			rows.append({
				"name": text(fields.get("display_name")),
				"rarity": rarities.get(int(num(fields.get("rarity"))), "").title(),
				"glyph": text(fields.get("glyph")),
				"tags": ", ".join(text(item) for item in as_list(fields.get("tags"))) or "—",
				"stackable": "yes" if fields.get("stackable") else "no",
				"description": text(fields.get("description")),
				"effects": format_effects(fields.get("effects")) or "—",
			})
		return {
			"id": "upgrades",
			"title": "Upgrades",
			"source": "data/upgrades/",
			"paragraphs": [
				"Draft cards, relics and boons are UpgradeDef resources. A weapon tag marks a card that rewires a power-bar weapon. Effects are rule keys. Numbers add, or multiply when the key is in RuleSet.MULTIPLY_KEYS. Pew Pressure steps are listed under Difficulty, not here.",
			],
			"tables": [{
				"caption": "Upgrades",
				"columns": [
					{"key": "name", "label": "Card"},
					{"key": "rarity", "label": "Rarity"},
					{"key": "glyph", "label": "Glyph"},
					{"key": "tags", "label": "Tags"},
					{"key": "stackable", "label": "Stack"},
					{"key": "description", "label": "Description"},
					{"key": "effects", "label": "Effects"},
				],
				"rows": rows,
			}],
		}

	def scoring(self) -> dict:
		combo = read(self.src / "combat" / "combo_meter.gd")
		idle = float(const(self.src / "combat" / "combo_meter.gd", "IDLE_WINDOW_S"))
		tiers = parse_const(combo, "TIER_KILLS")
		mults = parse_const(combo, "TIER_MULTS")
		cap = float(const(self.src / "combat" / "combo_meter.gd", "MAX_MULT"))
		rows = []
		for kills, mult in zip(tiers, mults):
			rows.append({"kills": kills, "multiplier": mult})
		return {
			"id": "scoring",
			"title": "Combo and scoring",
			"source": "src/combat/combo_meter.gd",
			"paragraphs": [
				"Each kill extends the streak and pays the enemy's points times the tier multiplier. The streak expires after %.1f seconds without a kill, and a hit taken drops it immediately. The multiplier caps at %s."
				% (idle, cap),
				"Enemy point values are on the enemy and boss tables. Medals pay the chain in Pickups, then the bonus rush prices that result separately.",
			],
			"tables": [{
				"caption": "Combo tiers",
				"columns": [
					{"key": "kills", "label": "Kills in the streak"},
					{"key": "multiplier", "label": "Multiplier"},
				],
				"rows": rows,
			}],
		}

	def achievements(self) -> dict:
		rules = parse_const(read(self.src / "core" / "achievement_defs.gd"), "RULES")
		rows = []
		for rule in rules:
			if not isinstance(rule, dict):
				continue
			if "all_of" in rule:
				need = []
				for part in as_list(rule.get("all_of")):
					if isinstance(part, dict):
						need.append("%s %s %s" % (part.get("stat"), part.get("op"), json.dumps(part.get("value"))))
				condition = " AND ".join(need)
			else:
				condition = "%s %s %s" % (rule.get("stat"), rule.get("op"), json.dumps(rule.get("value")))
			rows.append({
				"title": text(rule.get("title")),
				"id": text(rule.get("id")),
				"condition": condition,
			})
		return {
			"id": "achievements",
			"title": "Achievements",
			"source": "src/core/achievement_defs.gd",
			"paragraphs": [
				"Achievements are evaluated from the run's end-of-run stats and stored in user://achievements.cfg.",
			],
			"tables": [{
				"caption": "Achievements",
				"columns": [
					{"key": "title", "label": "Title"},
					{"key": "id", "label": "Id"},
					{"key": "condition", "label": "Condition"},
				],
				"rows": rows,
			}],
		}

	def settings(self) -> dict:
		rows = setting_rows(read(self.src / "core" / "settings.gd"), "src/core/settings.gd")
		rows += setting_rows(read(self.src / "core" / "accessibility_options.gd"), "src/core/accessibility_options.gd")
		return {
			"id": "settings",
			"title": "Settings",
			"source": "src/core/settings.gd",
			"paragraphs": [
				"Settings persist in user://settings.cfg. Accessibility options persist in user://accessibility.cfg. VFX reads Settings.reduced_motion(). Flash reduction damps screen flashes and strobing.",
				"Pause (Esc, P, or gamepad Back) opens Resume, Restart seed, Settings, Fusion Codex, and Quit. The settings panel writes master, sfx and music volume, screen shake, gore (Off, Low, Medium, High), reduced motion, CRT, auto-fire, run difficulty (Story, Easy, Normal, Hard, saved immediately and used the next time a run starts), and typing difficulty (Super Easy, Easy, Medium, Hard), segments, speed and text scale.",
				"ACCESS on the title opens the accessibility set: colorblind mode (0 none, 1 protanopia, 2 deuteranopia, 3 tritanopia), high-contrast bullets, game speed (0.5 to 1.0), hold-to-fire, flash reduction, captions, large HUD, dynamic difficulty and steady difficulty. Dynamic difficulty is off by default so the authored stage timeline stays put; steady locks it off even when dynamic is on.",
			],
			"tables": [{
				"caption": "Defaults",
				"columns": [
					{"key": "name", "label": "Setting"},
					{"key": "default", "label": "Default"},
					{"key": "note", "label": "Note"},
					{"key": "source", "label": "Source"},
				],
				"rows": rows,
			}],
		}

	def balance(self) -> dict:
		path = self.root / "docs" / "BALANCE.md"
		text_src = read(path)
		rows = []
		chunks = re.split(r"\n## Level ", text_src)
		for chunk in chunks[1:]:
			title = chunk.splitlines()[0].strip()
			metrics = {}
			for line in chunk.splitlines():
				match = re.match(r"\| ([^|]+) \| ([^|]+) \|", line)
				if match and match.group(1).strip() != "Metric":
					metrics[match.group(1).strip()] = match.group(2).strip()
			if not metrics:
				continue
			rows.append({
				"level": title,
				"clear": metrics.get("Clear rate", ""),
				"lives": metrics.get("Lives left, mean / minimum", ""),
				"time": metrics.get("Time to clear, mean", ""),
				"bosses": metrics.get("Bosses defeated, total / mean per run", ""),
				"peak": metrics.get("Peak enemies, mean / range", ""),
			})
		return {
			"id": "balance",
			"title": "Measured balance",
			"source": "docs/BALANCE.md",
			"paragraphs": [
				"These figures are quoted from docs/BALANCE.md. They are bot clears of one sector at rank 0, seeds 0–7, with the classic power bar. They are not a full-campaign measure.",
			],
			"tables": [{
				"caption": "Seeds 0–7, one sector",
				"columns": [
					{"key": "level", "label": "Level"},
					{"key": "clear", "label": "Clear rate"},
					{"key": "lives", "label": "Lives left, mean / min"},
					{"key": "time", "label": "Mean clear"},
					{"key": "bosses", "label": "Bosses defeated"},
					{"key": "peak", "label": "Peak enemies"},
				],
				"rows": rows,
			}],
		}

	def placements(self) -> dict[str, list[str]]:
		found: dict[str, list[str]] = {}
		for level in self.levels():
			name = self.doc_name(level)
			stage = self.fields(level["fields"].get("stage"))
			paths: set[str] = set()
			collect_enemies(stage.get("waves"), paths)
			track = self.doc(level["fields"].get("track"))
			if track:
				for segment in as_list(track["fields"].get("segments")):
					if isinstance(segment, dict):
						collect_enemies(segment.get("waves"), paths)
			for path in sorted(paths):
				found.setdefault(path, [])
				if name not in found[path]:
					found[path].append(name)
		return found

	def sprite_for(self, key: str, regions: list[str]) -> dict | None:
		if not key:
			return None
		if key in self.sprites:
			return self.sprites[key]
		art_docs = []
		for level in self.levels():
			if regions and self.doc_name(level) not in regions:
				continue
			art = self.doc(level["fields"].get("art"))
			if art:
				art_docs.append(art)
		if not art_docs:
			for level in self.levels():
				art = self.doc(level["fields"].get("art"))
				if art:
					art_docs.append(art)
		found = None
		for art in art_docs:
			found = resolve_sprite(self.root, art, key, self.catalog)
			if found:
				break
		self.sprites[key] = found
		return found


def collect_enemies(waves, into: set[str]) -> None:
	for wave in as_list(waves):
		if isinstance(wave, dict):
			path = res_of(wave.get("enemy"))
			if path:
				into.add(path)


def order_for(levels: list[dict], start_stage: int, playable: int) -> list[dict]:
	if len(levels) <= 1:
		return list(levels)
	rotating = levels[:-1]
	finale = levels[-1]
	start = start_stage if 2 <= start_stage <= playable else 1
	start -= 1
	count = len(rotating)
	ordered = [rotating[(start + index) % count] for index in range(count)]
	ordered.append(finale)
	return ordered


def boss_line(boss: dict) -> str:
	phases = []
	for phase in as_list(boss.get("phases")):
		if isinstance(phase, dict):
			name = text(phase.get("display_name")) or "Phase"
			if name not in phases:
				phases.append(name)
	if not phases:
		return "One continuous phase."
	if len(phases) == 1:
		return "Fights in a single phase, %s." % phases[0]
	return "Opens in %s, then %s." % (phases[0], ", ".join(phases[1:]))


def weak_line(boss: dict) -> str:
	exposing = []
	for part in as_list(boss.get("parts")):
		if isinstance(part, dict) and part.get("exposes_core"):
			exposing.append(part_name(text(part.get("id"))))
	if exposing:
		return "Break the %s to open the core." % and_join(exposing)
	if as_list(boss.get("hull_circles")):
		return "The core sits behind an armored hull."
	if num(boss.get("core_damage_mult"), 1) > 1.01:
		return "The core takes extra damage once it is open."
	return "The core is the weak point."


def tactical(fields: dict, manual: Manual) -> str:
	bits = []
	behavior = text(fields.get("behavior_id"))
	bits.append({
		"charge": "Charges straight in",
		"strafe": "Strafes and fires",
		"curve_dive": "Dives in on a curve",
		"flock": "Moves as a flock",
		"regroup": "Regroups under fire",
		"sniper_orbit": "Orbits and snipes",
	}.get(behavior, ""))
	bits = [bit for bit in bits if bit]
	if num(fields.get("front_shield_arc")) > 0:
		bits.append("front shield stops head-on shots")
	spawn = text(fields.get("spawn_id"))
	if spawn:
		bits.append("releases %s" % godot_capitalize(spawn))
	if num(fields.get("death_spawn_count")) > 0:
		bits.append("splits into %d" % int(num(fields.get("death_spawn_count"))))
	if not bits:
		if as_list(fields.get("patterns")):
			bits.append("Holds position and fires")
		elif num(fields.get("hp")) <= 1.5:
			bits.append("Light hull")
		else:
			bits.append("Tough hull")
	if num(fields.get("hp")) >= 12:
		bits.append("HP %d" % round_int(fields.get("hp")))
	del manual
	return clip(". ".join(bits), 88)


def weapon_notes(fields: dict, kind: str) -> str:
	notes = []
	if kind == "CHAIN":
		notes.append("%s hops, range %s" % (int(num(fields.get("chain_hops"))), num(fields.get("chain_range"))))
	if kind == "MISSILE":
		notes.append("speed %s, blast %s" % (num(fields.get("missile_speed")), num(fields.get("missile_blast_radius"))))
	if kind == "RIPPLE":
		notes.append("speed %s, life %ss" % (num(fields.get("ripple_speed")), num(fields.get("ripple_lifetime"))))
	if kind in ("BEAM", "RAIL"):
		notes.append("width %s, range %s" % (num(fields.get("width")), num(fields.get("max_range"))))
	if num(fields.get("charge_time")) > 0:
		notes.append("charge ×%s damage, %s volleys" % (num(fields.get("charge_damage_mult")), int(num(fields.get("charge_pattern_mult")))))
	return "; ".join(notes) or "—"


def format_effects(effects) -> str:
	if not isinstance(effects, dict) or not effects:
		return ""
	parts = []
	for key in effects:
		value = effects[key]
		if isinstance(value, float) and value.is_integer():
			value = int(value)
		parts.append("%s %s" % (key, value))
	return ", ".join(parts)


def set_pieces(track: dict | None) -> list[dict]:
	if not track:
		return []
	found = []
	for segment in as_list(track["fields"].get("segments")):
		if not isinstance(segment, dict):
			continue
		segment_name = text(segment.get("display_name")) or text(segment.get("biome")) or text(segment.get("id"))
		for piece in as_list(segment.get("set_pieces")):
			if not isinstance(piece, dict):
				continue
			found.append({
				"segment": segment_name,
				"id": text(piece.get("id")),
				"label": text(piece.get("label")),
				"event": text(piece.get("event")),
				"enemy": piece.get("enemy"),
			})
	return found


def key_label(name: str) -> str:
	special = {
		"KEY_SPACE": "Space",
		"KEY_ESCAPE": "Esc",
		"KEY_ENTER": "Enter",
		"KEY_KP_ENTER": "Numpad Enter",
		"KEY_SHIFT": "Shift",
		"KEY_UP": "Up",
		"KEY_DOWN": "Down",
		"KEY_LEFT": "Left",
		"KEY_RIGHT": "Right",
		"KEY_BRACKETLEFT": "[",
		"KEY_BRACKETRIGHT": "]",
		"JOY_BUTTON_A": "A",
		"JOY_BUTTON_B": "B",
		"JOY_BUTTON_X": "X",
		"JOY_BUTTON_Y": "Y",
		"JOY_BUTTON_LEFT_SHOULDER": "LB",
		"JOY_BUTTON_RIGHT_SHOULDER": "RB",
		"JOY_BUTTON_RIGHT_STICK": "Right stick click",
		"JOY_BUTTON_START": "Start",
		"JOY_BUTTON_BACK": "Back",
		"JOY_BUTTON_DPAD_UP": "D-pad up",
		"JOY_BUTTON_DPAD_DOWN": "D-pad down",
		"JOY_BUTTON_DPAD_LEFT": "D-pad left",
		"JOY_BUTTON_DPAD_RIGHT": "D-pad right",
	}
	if name in special:
		return special[name]
	if name.startswith("KEY_KP_") and name[7:].isdigit():
		return "Numpad " + name[7:]
	if name.startswith("KEY_"):
		rest = name[4:]
		if len(rest) == 1 or (rest.startswith("F") and rest[1:].isdigit()):
			return rest
	return name


def axis_label(axis: str, sign: float) -> str:
	pairs = {
		("JOY_AXIS_LEFT_Y", -1.0): "Left stick up",
		("JOY_AXIS_LEFT_Y", 1.0): "Left stick down",
		("JOY_AXIS_LEFT_X", -1.0): "Left stick left",
		("JOY_AXIS_LEFT_X", 1.0): "Left stick right",
		("JOY_AXIS_TRIGGER_LEFT", 1.0): "Left trigger",
		("JOY_AXIS_TRIGGER_RIGHT", 1.0): "Right trigger",
	}
	return pairs.get((axis, float(sign)), axis)


def title_keys(src: Path) -> list[dict]:
	options = read(src / "ui" / "run_options_panel.gd")
	shell = read(src / "ui" / "meta_shell.gd")
	rows = [
		{
			"label": "Pew Pressure down / up",
			"keyboard": "Left / Right",
			"gamepad": "",
			"source": "src/ui/run_options_panel.gd",
			"_need": 'event.is_action_pressed("ui_left")' in options and 'event.is_action_pressed("ui_right")' in options,
		},
	]
	calls = {
		"cycle_difficulty": "Cycle difficulty",
		"toggle_daily": "Toggle Daily Run",
		"toggle_type_pew": "Toggle Type Pew",
		"open_codex": "Fusion Codex",
	}
	for key_name, button, call in re.findall(
		r"_is_key\(event, (KEY_[A-Z0-9]+)\)(?: or _is_button\(event, (JOY_[A-Z0-9_]+)\))?:\n\t\t(\w+)\(",
		options,
	):
		rows.append({
			"label": calls.get(call, call),
			"keyboard": key_label(key_name),
			"gamepad": key_label(button) if button else "",
			"source": "src/ui/run_options_panel.gd",
		})
	if len(rows) < 6:
		raise ParseError("title-screen keys missing from run_options_panel.gd")
	if not re.search(r"key\.keycode != KEY_L", shell):
		raise ParseError("meta_shell.gd no longer binds KEY_L")
	rows.append({
		"label": "Cycle starting loadout",
		"keyboard": "L",
		"gamepad": "",
		"source": "src/ui/meta_shell.gd",
	})
	if any(row.get("_need") is False for row in rows):
		raise ParseError("title pressure keys were not found")
	for row in rows:
		row.pop("_need", None)
	return rows


def comment_above(text: str, symbol: str) -> str:
	match = re.search(rf"((?:^[ \t]*##.*\n)+)[ \t]*static func {re.escape(symbol)}\b", text, re.M)
	if match is None:
		return ""
	lines = []
	for line in match.group(1).splitlines():
		lines.append(re.sub(r"^[ \t]*## ?", "", line).strip())
	return " ".join(line for line in lines if line)


def setting_rows(text: str, source: str) -> list[dict]:
	rows = []
	lines = text.splitlines()
	for index, line in enumerate(lines):
		match = re.match(
			r"\s*const (DEFAULT_[A-Z0-9_]+)\b(?:\s*:\s*[A-Za-z0-9_\[\].]+)?\s*:?=\s*(.+)$",
			line,
		)
		if match is None:
			continue
		value, _end = parse_literal(match.group(2))
		note = ""
		for prev in range(index - 1, max(-1, index - 6), -1):
			stripped = lines[prev].strip()
			if stripped.startswith("##"):
				note = stripped[2:].strip() + ((" " + note) if note else "")
			elif stripped == "":
				continue
			else:
				break
		rows.append({
			"name": match.group(1).replace("DEFAULT_", "").lower(),
			"default": json.dumps(value),
			"note": note,
			"source": source,
		})
	return rows


def resolve_sprite(root: Path, art: dict, key: str, catalog: dict) -> dict | None:
	files = index_art(root, art, catalog)
	key_map = catalog.get(res_of(art["fields"].get("key_map")))
	aliases = as_dict(key_map["fields"].get("aliases")) if key_map else {}
	frame_counts = as_dict(key_map["fields"].get("frame_counts")) if key_map else {}
	loop_frames = as_dict(key_map["fields"].get("loop_frames")) if key_map else {}
	stems = candidates(key, aliases)
	for stem in stems:
		found = resolve_stem(files, stem, frame_counts, loop_frames)
		if found:
			found["fps"] = num(art["fields"].get("anim_fps"), 12) or 12
			found["key"] = key
			return found
	fallback = res_of(art["fields"].get("fallback"))
	if fallback and fallback in catalog:
		return resolve_sprite(root, catalog[fallback], key, catalog)
	return None


def candidates(key: str, aliases: dict) -> list[str]:
	listed = aliases.get(key)
	if not isinstance(listed, list):
		return [key]
	names = [text(item) for item in listed]
	if key in names:
		return names
	return [key] + [name for name in names if name != key]


def resolve_stem(files: dict[str, Path], stem: str, frame_counts: dict, loop_frames: dict) -> dict | None:
	direct = stem + ".png"
	if direct in files and not direct.lower().endswith("_n.png"):
		frames = max(1, int(num(frame_counts.get(stem), 1)))
		return sprite_record(files[direct], frames, loop_frames.get(stem, frames))
	strips = []
	for name, path in files.items():
		if name.startswith(stem + "_strip") and not name.endswith("_n.png"):
			count = name[len(stem + "_strip") : -len(".png")]
			if count.isdigit() and int(count) > 0:
				strips.append((name, path, int(count)))
	if not strips:
		return None
	_name, path, frames = sorted(strips)[0]
	return sprite_record(path, frames, loop_frames.get(stem, frames))


def sprite_record(path: Path, frames: int, loop) -> dict | None:
	size = png_size(path)
	if size is None:
		return None
	width, height = size
	frames = max(1, int(frames))
	loop_count = max(1, int(num(loop, frames)))
	if path.stat().st_size > 1_500_000:
		return {
			"key": "",
			"file": "",
			"bytes": path.stat().st_size,
			"frames": frames,
			"frame_w": width // frames,
			"frame_h": height,
			"loop": loop_count,
			"skipped": True,
		}
	return {
		"file": path.as_posix(),
		"frames": frames,
		"frame_w": max(1, width // frames),
		"frame_h": height,
		"loop": min(loop_count, frames),
		"bytes": path.stat().st_size,
		"skipped": False,
	}


def index_art(root: Path, art: dict, catalog: dict) -> dict[str, Path]:
	files: dict[str, Path] = {}
	for folder in art_folders(art):
		scan_art(root, folder, files, 0)
	return files


def art_folders(art: dict) -> list[str]:
	fields = art["fields"]
	folders = []
	root_dir = text(fields.get("root_dir"))
	if root_dir:
		folders.append(root_dir)
	for folder in as_list(fields.get("search_dirs")):
		if text(folder) and text(folder) not in folders:
			folders.append(text(folder))
	return folders


def scan_art(root: Path, res_dir: str, files: dict[str, Path], depth: int) -> None:
	if depth > 4 or not res_dir.startswith("res://"):
		return
	directory = root / res_dir[len("res://") :]
	if not directory.is_dir():
		return
	for entry in sorted(directory.iterdir()):
		if entry.name.startswith("_") or entry.name.startswith("."):
			continue
		if entry.is_dir():
			scan_art(root, res_dir.rstrip("/") + "/" + entry.name, files, depth + 1)
			continue
		if entry.suffix.lower() != ".png":
			continue
		lower = entry.name.lower()
		if lower.endswith("_contact.png") or "contact_sheet" in lower:
			continue
		files.setdefault(entry.name, entry)


def build_manual(root: Path) -> dict:
	return Manual(root).build()


def main() -> None:
	parser = argparse.ArgumentParser(description="Extract the Shotty Pew Pew 2 manual JSON")
	parser.add_argument("--out", type=Path, default=None)
	parser.add_argument("--root", type=Path, default=None)
	args = parser.parse_args()
	root = args.root or repo_root_from(Path(__file__).resolve())
	manual = build_manual(root)
	payload = json.dumps(manual, indent=2, ensure_ascii=False) + "\n"
	if args.out:
		args.out.parent.mkdir(parents=True, exist_ok=True)
		args.out.write_text(payload, encoding="utf-8")
		print("wrote %s (%d bytes)" % (args.out, len(payload.encode("utf-8"))))
	else:
		print(payload)


if __name__ == "__main__":
	main()
