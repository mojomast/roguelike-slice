extends GutTest
## TST-8 boss data lint. Loads every shipped boss definition and checks the
## contract the fight code relies on before it reaches the camera: a positive HP
## pool with at least one phase, every referenced phase pattern present and
## loadable, phase boundaries strictly ordered inside the HP range, and sprite
## keys that are both named and documented in the asset contract.
##
## Phases may legitimately declare no patterns (the Clot Colossus's Globs phase
## vents through its destructible sacs), so an empty phase pattern list is
## accepted; every pattern a phase does declare must be present and loadable.

const BOSSES_DIR := "res://data/bosses"
const CONTRACT := "res://docs/ASSET_CONTRACT.md"


func _boss_defs() -> Array[Resource]:
	var defs := ResourceDirectory.load_all(BOSSES_DIR)
	assert_gt(defs.size(), 0, "the boss data folder contains resources")
	return defs


func test_every_boss_has_positive_hp_and_phases() -> void:
	var defs := _boss_defs()
	var checked := 0
	for def: BossDef in defs:
		assert_not_null(def, "boss resource loads as a BossDef")
		if def == null:
			continue
		checked += 1
		assert_ne(String(def.id), "", "%s names an id" % def.resource_path)
		assert_gt(def.hp, 0.0, "%s has positive hp" % def.id)
		assert_gt(def.phases.size(), 0, "%s declares at least one phase" % def.id)
	assert_eq(checked, defs.size(), "every boss resource loads as a BossDef")


func test_boss_phase_patterns_exist() -> void:
	var defs := _boss_defs()
	var pattern_count := 0
	for def: BossDef in defs:
		for i in def.phases.size():
			var phase: BossPhaseDef = def.phases[i]
			assert_not_null(phase, "%s phase %d is present" % [def.id, i])
			if phase == null:
				continue
			for j in phase.patterns.size():
				var pattern: PatternDef = phase.patterns[j]
				assert_not_null(pattern,
					"%s phase %d pattern %d is present" % [def.id, i, j])
				if pattern == null:
					continue
				pattern_count += 1
				assert_ne(String(pattern.id), "",
					"%s phase %d pattern %d has an id" % [def.id, i, j])
				assert_not_null(pattern.bullet,
					"%s phase %d pattern %s names a bullet" % [def.id, i, pattern.id])
				_assert_pattern_loads(pattern,
					"%s phase %d pattern %d" % [def.id, i, j])
	assert_gt(pattern_count, 0, "the boss data declares phase patterns")


func test_boss_phase_thresholds_are_ordered() -> void:
	var defs := _boss_defs()
	for def: BossDef in defs:
		assert_gt(def.phases.size(), 0, "%s declares at least one phase" % def.id)
		var previous: float = 1.0
		for i in def.phases.size():
			var phase: BossPhaseDef = def.phases[i]
			assert_not_null(phase, "%s phase %d is present" % [def.id, i])
			if phase == null:
				continue
			var threshold: float = phase.starts_below
			assert_gt(threshold, 0.0,
				"%s phase %d starts inside the hp range" % [def.id, i])
			assert_lte(threshold, 1.0,
				"%s phase %d starts at or below full hp" % [def.id, i])
			assert_gt(threshold * def.hp, 0.0,
				"%s phase %d begins above zero hp" % [def.id, i])
			assert_lte(threshold * def.hp, def.hp,
				"%s phase %d begins within the hp pool" % [def.id, i])
			if i == 0:
				assert_almost_eq(threshold, 1.0, 0.001,
					"%s opens at full hp" % def.id)
			else:
				assert_lt(threshold, previous,
					"%s phase %d starts strictly below the previous phase" % [def.id, i])
			previous = threshold


func test_boss_keys_are_nonempty_and_documented() -> void:
	var contract := FileAccess.get_file_as_string(CONTRACT)
	assert_ne(contract, "", "the asset contract exists")
	var defs := _boss_defs()
	for def: BossDef in defs:
		assert_false(def.sprite_key.is_empty(),
			"%s names a hull sprite key" % def.id)
		assert_false(def.core_sprite_key.is_empty(),
			"%s names a core sprite key" % def.id)
		if not def.sprite_key.is_empty():
			assert_string_contains(contract, def.sprite_key,
				"the asset contract documents %s" % def.sprite_key)
		if not def.core_sprite_key.is_empty():
			assert_string_contains(contract, def.core_sprite_key,
				"the asset contract documents %s" % def.core_sprite_key)


func _assert_pattern_loads(pattern: PatternDef, context: String) -> void:
	if pattern.resource_path.is_empty():
		return
	assert_true(ResourceLoader.exists(pattern.resource_path),
		"%s resource exists at %s" % [context, pattern.resource_path])
