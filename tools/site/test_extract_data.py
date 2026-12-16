#!/usr/bin/env python3
"""Checks the manual extract against resources, not against guesses."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from builds import loadouts_html  # noqa: E402
from extract_data import build_manual  # noqa: E402
from tres import load_tres, repo_root_from  # noqa: E402


ROOT = repo_root_from(Path(__file__).resolve())


def section(manual: dict, section_id: str) -> dict:
	for item in manual["sections"]:
		if item["id"] == section_id:
			return item
	raise AssertionError(section_id)


def table(manual: dict, section_id: str, caption: str) -> list[dict]:
	for item in section(manual, section_id)["tables"]:
		if item["caption"] == caption:
			return item["rows"]
	raise AssertionError(caption)


class ExtractDataTest(unittest.TestCase):
	@classmethod
	def setUpClass(cls) -> None:
		cls.manual = build_manual(ROOT)

	def test_identity_comes_from_project_and_readme(self) -> None:
		game = self.manual["game"]
		self.assertEqual(game["name"], "Shotty Pew Pew 2")
		self.assertEqual(game["version"], "2.1.0")
		self.assertEqual(game["engine_pin"], "4.8-stable")
		self.assertEqual(game["engine"], "Godot " + game["engine_pin"].split("-", 1)[0])
		self.assertIn("power bar is a deck", game["pitch"])
		self.assertIn("Kyle Durepos", self.manual["credits"]["copyright"])

	def test_laser_and_splitter_and_bosses(self) -> None:
		weapons = {row["id"]: row for row in table(self.manual, "weapons", "Weapons")}
		self.assertEqual(len(weapons), 28)
		self.assertEqual(weapons["laser"]["kind"], "BEAM")
		self.assertEqual(weapons["laser"]["damage"], 15.0)
		self.assertEqual(weapons["laser"]["essence"], "beam")
		enemies = {row["id"]: row for row in table(self.manual, "enemies", "Enemies")}
		self.assertEqual(len(enemies), 87)
		self.assertIn("splits into 3", enemies["splitter"]["note"])
		self.assertEqual(enemies["splitter"]["hp"], 3.0)
		bosses = {row["id"]: row for row in table(self.manual, "bosses", "Bosses")}
		self.assertEqual(len(bosses), 16)
		self.assertEqual(bosses["core_warden"]["hp"], 320.0)
		self.assertIn("armored hull", bosses["core_warden"]["weak"])
		self.assertIn("fore turret", bosses["dreadnought"]["weak"])
		self.assertIn("aft turret", bosses["dreadnought"]["weak"])

	def test_stage_select_order_and_classified_finale(self) -> None:
		regions = self.manual["regions"]
		self.assertEqual(
			[row["card_name"] for row in regions],
			["Neon Reef", "Iron Lattice", "Crimson Vein", "Cel Shock", "CLASSIFIED"],
		)
		self.assertEqual(regions[0]["tagline"], "THE CITY THAT SHOOTS BACK")
		self.assertEqual(regions[0]["boss"], "Core Warden")
		self.assertTrue(regions[-1]["classified"])
		self.assertEqual(regions[-1]["name"], "Hive Forge")
		self.assertEqual(regions[-1]["lock_line"], "Clear all 4 regions to unlock")
		self.assertIn("Forge Core", regions[-1]["briefing"])
		orders = table(self.manual, "stages", "Run order from each start")
		self.assertEqual(
			orders[0]["order"],
			"Neon Reef → Iron Lattice → Crimson Vein → Cel Shock → Hive Forge",
		)
		self.assertTrue(orders[1]["order"].endswith("Hive Forge"))
		self.assertNotIn("Hive Forge →", orders[1]["order"])

	def test_controls_match_input_setup(self) -> None:
		actions = {row["action"]: row for row in table(self.manual, "controls", "InputMap actions")}
		self.assertEqual(actions["fire"]["keyboard"], "Z, J, Space")
		self.assertEqual(actions["fire"]["gamepad"], "A")
		self.assertIn("Shift", actions["power"]["keyboard"])
		self.assertIn("LB", actions["dash"]["gamepad"])
		self.assertIn("Left trigger", actions["charge"]["gamepad"])
		self.assertIn("Right trigger", actions["lock_on"]["gamepad"])
		title = table(self.manual, "controls", "Title screen")
		labels = {row["label"]: row for row in title}
		self.assertEqual(labels["Toggle Daily Run"]["keyboard"], "D")
		self.assertEqual(labels["Toggle Daily Run"]["gamepad"], "X")
		self.assertEqual(labels["Fusion Codex"]["keyboard"], "C")
		self.assertEqual(labels["Cycle starting loadout"]["keyboard"], "L")
		self.assertIn("[", [row["keyboard"] for row in title])
		self.assertIn("]", [row["keyboard"] for row in title])

	def test_difficulty_pressure_combo_shop_achievements(self) -> None:
		modes = {row["mode"]: row for row in table(self.manual, "difficulty", "Difficulty modes")}
		self.assertEqual(modes["Story"]["bullet_speed"], 0.6)
		self.assertEqual(modes["Story"]["extra_lives"], 4)
		self.assertEqual(modes["Story"]["ranked"], "no")
		self.assertEqual(modes["Normal"]["bullet_speed"], 1.0)
		self.assertEqual(modes["Normal"]["ranked"], "yes")
		self.assertEqual(modes["Hard"]["damage_taken"], 1.15)
		self.assertEqual(len(table(self.manual, "difficulty", "Pew Pressure steps")), 8)
		combo = table(self.manual, "scoring", "Combo tiers")
		self.assertEqual([row["kills"] for row in combo], [0, 5, 12, 22, 35])
		self.assertEqual(combo[-1]["multiplier"], 4.0)
		shop = table(self.manual, "economy", "Shop price by sector (rounded)")
		self.assertEqual(shop[0]["common"], 26)
		self.assertEqual(shop[0]["uncommon"], 69)
		achievements = table(self.manual, "achievements", "Achievements")
		self.assertEqual(len(achievements), 12)
		self.assertEqual(achievements[0]["title"], "Reef Breaker")
		self.assertEqual(achievements[0]["condition"], 'sectors_cleared >= 1')

	def test_loadouts_fusions_and_balance_quote(self) -> None:
		loadouts = {row["name"]: row for row in table(self.manual, "weapons", "Starting loadouts")}
		self.assertEqual(loadouts["Vanguard"]["weapon"], "Rail")
		self.assertEqual(loadouts["Vanguard"]["options"], 1)
		self.assertEqual(loadouts["Vanguard"]["modifiers"], "pulse_drive")
		self.assertEqual(loadouts["Salvo"]["weapon"], "Missile")
		self.assertEqual(len(table(self.manual, "fusions", "Recipes")), 30)
		self.assertEqual(len(table(self.manual, "fusions", "Essences")), 7)
		balance = table(self.manual, "balance", "Seeds 0–7, one sector")
		self.assertEqual(balance[0]["level"], "1: Neon Reef")
		self.assertEqual(balance[0]["clear"], "8/8 (100.00%)")
		upgrades = table(self.manual, "upgrades", "Upgrades")
		self.assertEqual(len(upgrades), 158)
		identities = {row["name"]: row for row in upgrades
			if "archetype" in row["tags"] and "evolution" not in row["tags"]}
		self.assertEqual(set(identities), {
			"Mirror Engine", "Solar Lance", "Graviton Well", "Chrono Fracture",
			"Thunder Cathedral", "Blood Bloom", "Orbital Foundry", "Phase Guillotine",
			"Singularity Driver", "Storm Harvester", "Prismatic Choir", "Void Anchors",
		})
		evolutions = {row["name"]: row for row in upgrades if "evolution" in row["tags"]}
		self.assertEqual(len(evolutions), 24)
		for card in evolutions.values():
			self.assertIn("Requires ", card["description"])
			self.assertTrue(any(name in card["description"] for name in identities),
				"each evolution explains which equipped identity it needs")
		for name, card in (identities | evolutions).items():
			self.assertEqual(card["stackable"], "no", name)
			self.assertTrue(card["description"], name)

	def test_settings_defaults(self) -> None:
		rows = {row["name"]: row for row in table(self.manual, "settings", "Defaults")}
		self.assertEqual(rows["auto_fire"]["default"], "true")
		self.assertEqual(rows["reduced_motion"]["default"], "false")
		self.assertEqual(rows["music_volume"]["default"], "0.8")
		self.assertEqual(rows["gore_intensity"]["default"], "3")
		self.assertEqual(rows["flash_reduction"]["default"], "false")
		self.assertEqual(rows["colorblind_mode"]["default"], "0")
		self.assertIn("0 off", rows["gore_intensity"]["note"])

	def test_builds_gallery_quotes_layer_data(self) -> None:
		section_doc = section(self.manual, "builds")
		cards = {card["id"]: card for card in section_doc["cards"]}
		named = [card for card in cards.values() if card["kind"] == "named"]
		wild = [card for card in cards.values() if card["kind"] == "wild"]
		self.assertEqual(len(named), 14)
		self.assertGreaterEqual(len(wild), 3)
		spread = load_tres(ROOT / "data" / "layers" / "patterns" / "spread.tres")
		sun = cards["sun_lance"]
		self.assertEqual(sun["layers"][0]["describe"], spread["fields"]["blurb"])
		self.assertEqual([row["id"] for row in sun["layers"]], ["spread", "pierce", "burn"])
		granted = set()
		for piece in sun["loadouts"][0]["pieces"]:
			for grant in piece["grants"]:
				granted.add(grant["id"])
		self.assertTrue({"spread", "pierce", "burn"} <= granted)
		self.assertEqual(sun["loadouts"][0]["slot"], "primary")
		self.assertEqual(len(sun["loadouts"]), 1)
		dual = [card for card in cards.values() if card["kind"] == "dual"]
		self.assertGreaterEqual(len(dual), 6)
		self.assertLessEqual(len(dual), 8)
		swaps = [card for card in dual if card["capture"]["swap"]]
		self.assertGreaterEqual(len(swaps), 1)
		rack = cards["dual_sun_thunder"]
		self.assertEqual([row["slot"] for row in rack["loadouts"]], ["primary", "secondary"])
		self.assertEqual([row["id"] for row in rack["layers"]], ["spread", "pierce", "burn"])
		self.assertEqual([row["id"] for row in rack["parked_layers"]], ["boomerang", "chain", "shock"])
		self.assertIn("Live gun", loadouts_html(rack["loadouts"]))
		self.assertIn("Parked gun", loadouts_html(rack["loadouts"]))
		shatter = load_tres(ROOT / "data" / "layers" / "reactions" / "shatter.tres")
		glass = cards["shatterglass"]
		self.assertEqual(glass["reactions"][0]["id"], "shatter")
		self.assertEqual(glass["reactions"][0]["describe"], shatter["fields"]["blurb"])
		self.assertEqual(cards["sun_lance"]["reactions"], [])
		fan_kinds = {piece["kind"] for piece in cards["plasma_fan"]["loadouts"][0]["pieces"]}
		self.assertIn("capsules", fan_kinds)
		fan_grants = {grant["id"] for piece in cards["plasma_fan"]["loadouts"][0]["pieces"] for grant in piece["grants"]}
		self.assertIn("fork", fan_grants)
		levels = {card["capture"]["level"] for card in cards.values()}
		self.assertEqual(levels, {"level_1", "level_2", "level_3", "level_4", "level_5"})
		second = loadouts_html([
			sun["loadouts"][0],
			{"slot": "secondary", "pieces": sun["loadouts"][0]["pieces"], "missing": []},
		])
		self.assertIn("Live gun", second)
		self.assertIn("Parked gun", second)
		self.assertIn("How to assemble", loadouts_html(sun["loadouts"]))


if __name__ == "__main__":
	unittest.main()
