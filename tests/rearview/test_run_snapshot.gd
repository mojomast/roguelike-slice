extends GutTest

const SNAPSHOT_SCRIPT = preload("res://src/rearview/run_snapshot.gd")


func _authoritative_state() -> Dictionary:
	return {
		"schema_version": SNAPSHOT_SCRIPT.SCHEMA_VERSION,
		"transaction_id": "rear-test-17",
		"sector_id": &"level_1",
		"simulation_tick": 481,
		"authoritative_time": 8.0166667,
		"weapon_slots": [
			{"id": &"speed", "level": 2, "weapon_id": &"standard", "levels": [1, 2]},
			{"id": &"laser", "level": 1, "weapon_id": &"rail", "charge": 0.375},
		],
		"fusion": {
			"essences": [&"burn", &"pierce", &"burn"],
			"active_recipe": &"sun_lance",
			"ignited": true,
			"layers": [{"id": &"orbit", "stacks": 2, "timer": 1.25}],
		},
		"health": {
			"lives": 3,
			"current": 4,
			"shield": 1,
			"invulnerability": 0.5,
			"abilities": {"dash": 2, "bomb": 1, "parry_cooldown": 0.125},
			"alive": true,
		},
		"score": {"total": 12400, "chain": 6, "multiplier": 2.0, "unbanked_mode_score": 0},
		"inventory": {
			"capsules": 3,
			"cursor": 2,
			"upgrades": [{"id": &"rail_driver", "stacks": 1}],
			"relics": [&"lucky_glyph"],
			"scrap": 85,
		},
		"persistent_modifiers": {
			"rules": {"damage_mult": 1.25, "option_cap": 4, "cancel_on_kill": true},
			"pressure": 2,
			"difficulty": &"normal",
			"reduced_motion": false,
		},
		"run_seed": 918273,
		"cooldowns": {
			"slots": {"speed": 0.0, "laser": 0.2},
			"fusion_procs": {"sun_lance": 0.75},
			"weapon_heat": [0.1, 0.45],
		},
		"music_position": 31.75,
	}


func test_snapshot_round_trips_every_authoritative_field() -> void:
	var source: Dictionary = _authoritative_state()
	var snapshot: SNAPSHOT_SCRIPT = SNAPSHOT_SCRIPT.new(source)
	assert_true(snapshot.is_valid(), snapshot.validation_error())
	assert_eq(snapshot.to_dict(), source)
	for field: StringName in SNAPSHOT_SCRIPT.REQUIRED_FIELDS:
		assert_true(snapshot.to_dict().has(field), "round trip retains %s" % field)
		assert_eq(snapshot.to_dict()[field], source[field], "authoritative field %s is unchanged" % field)

	var source_slots: Array = source["weapon_slots"]
	var source_slot: Dictionary = source_slots[0]
	var source_levels: Array = source_slot["levels"]
	source_levels[0] = 99
	var captured_slots: Array = snapshot.to_dict()["weapon_slots"]
	var captured_slot: Dictionary = captured_slots[0]
	assert_eq(captured_slot["levels"], [1, 2], "capture deep-copies nested arrays")

	var detached: Dictionary = snapshot.to_dict()
	var detached_fusion: Dictionary = detached["fusion"]
	detached_fusion["essences"] = [&"void"]
	var detached_inventory: Dictionary = detached["inventory"]
	var detached_upgrades: Array = detached_inventory["upgrades"]
	var detached_upgrade: Dictionary = detached_upgrades[0]
	detached_upgrade["stacks"] = 40
	assert_eq(snapshot.to_dict()["fusion"]["essences"], [&"burn", &"pierce", &"burn"])
	assert_eq(snapshot.to_dict()["inventory"]["upgrades"][0]["stacks"], 1,
		"to_dict returns a deep copy rather than live snapshot state")

	var unknown: SNAPSHOT_SCRIPT = SNAPSHOT_SCRIPT.new({"schema_version": 999})
	assert_false(unknown.is_valid(), "unknown versions are rejected before a mode can begin")
	assert_null(unknown.take_result())


func test_snapshot_is_returned_exactly_once() -> void:
	var snapshot: SNAPSHOT_SCRIPT = SNAPSHOT_SCRIPT.new(_authoritative_state())
	var first: Variant = snapshot.take_result()
	assert_not_null(first)
	assert_true(first is Dictionary)
	assert_eq(first, _authoritative_state(), "the one result is the complete final state")
	assert_true(snapshot.result_taken())
	assert_null(snapshot.take_result(), "a duplicate return is a quiet no-op")
	assert_null(snapshot.take_result(), "later duplicate returns are also quiet no-ops")
	assert_eq(snapshot.to_dict(), {}, "the completed snapshot no longer exposes mutable result state")
