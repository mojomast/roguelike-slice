extends GutTest
## TST-29 boss data lint. A read-only sweep of data/bosses/*.tres that checks the
## contract the fight code relies on: every boss loads with a positive HP pool
## and at least one phase, phase HP thresholds strictly descend, every phase
## names at least one loadable attack pattern, hull/core art keys are non-empty
## and resolve through an art-set lookup, and the weak-point core sits inside
## the authored hull with a positive radius.

const BOSSES_DIR := "res://data/bosses"
const ART_DIR := "res://data/art"
## Boss ids exempt from a check because the shipped data legitimately fails it.
## The Clot Colossus's second phase vents through its destructible sacs instead
## of owning a phase pattern, so it has no phase-local attack to load. Recorded
## in docs/progress/TST-29.md; do not change the data to satisfy the lint.
const KNOWN_ISSUES: Dictionary = {
	"clot_colossus": "phase 'Globs' declares no patterns and vents through its sacs (data/bosses/clot_colossus.tres)",
}


func _boss_defs() -> Array[BossDef]:
	var out: Array[BossDef] = []
	for res: Resource in ResourceDirectory.load_all(BOSSES_DIR):
		assert_true(res is BossDef, "%s loads as a BossDef" % res.resource_path)
		if res is BossDef:
			out.append(res as BossDef)
	return out


func _art_skins() -> Array[SkinDef]:
	var out: Array[SkinDef] = []
	for res: Resource in ResourceDirectory.load_all(ART_DIR):
		if res is SkinDef:
			out.append(res as SkinDef)
	return out


func _resolves(skins: Array[SkinDef], key: String) -> bool:
	for skin: SkinDef in skins:
		if not skin.lookup(key).is_empty():
			return true
	return false


func test_every_boss_def_loads_with_positive_hp() -> void:
	var defs := _boss_defs()
	assert_gt(defs.size(), 0, "the boss data folder contains BossDefs")
	for def: BossDef in defs:
		assert_ne(String(def.id), "", "%s names an id" % def.resource_path)
		assert_gt(def.hp, 0.0, "%s has a positive hp pool" % def.id)
		assert_gt(def.phases.size(), 0, "%s declares at least one phase" % def.id)
		assert_gt(def.core_radius, 0.0, "%s has a positive core radius" % def.id)
		var half := def.size * 0.5
		assert_lte(absf(def.core_offset.x), half.x,
			"%s core_offset.x %.1f sits inside width %.1f" %
			[def.id, def.core_offset.x, def.size.x])
		assert_lte(absf(def.core_offset.y), half.y,
			"%s core_offset.y %.1f sits inside height %.1f" %
			[def.id, def.core_offset.y, def.size.y])


func test_every_boss_sprite_and_core_key_resolves() -> void:
	var skins := _art_skins()
	assert_gt(skins.size(), 0, "the art data folder contains SkinDefs")
	for def: BossDef in _boss_defs():
		assert_false(def.sprite_key.is_empty(),
			"%s names a non-empty hull sprite key" % def.id)
		assert_false(def.core_sprite_key.is_empty(),
			"%s names a non-empty core sprite key" % def.id)
		if not def.sprite_key.is_empty():
			assert_true(_resolves(skins, def.sprite_key),
				"%s hull key '%s' resolves through an art skin lookup" %
				[def.id, def.sprite_key])
		if not def.core_sprite_key.is_empty():
			assert_true(_resolves(skins, def.core_sprite_key),
				"%s core key '%s' resolves through an art skin lookup" %
				[def.id, def.core_sprite_key])


func test_boss_phases_are_ordered_and_have_patterns() -> void:
	for def: BossDef in _boss_defs():
		assert_gt(def.phases.size(), 0, "%s declares at least one phase" % def.id)
		var previous := 2.0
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
			if i > 0:
				assert_lt(threshold, previous,
					"%s phase %d starts strictly below phase %d" %
					[def.id, i, i - 1])
			previous = threshold
			if not KNOWN_ISSUES.has(String(def.id)):
				assert_gt(phase.patterns.size(), 0,
					"%s phase %d names at least one attack pattern" % [def.id, i])
			for j in phase.patterns.size():
				var pattern: PatternDef = phase.patterns[j]
				assert_not_null(pattern,
					"%s phase %d pattern %d is present" % [def.id, i, j])
				if pattern == null:
					continue
				assert_ne(pattern.resource_path, "",
					"%s phase %d pattern %d has a resource path" % [def.id, i, j])
				assert_true(ResourceLoader.exists(pattern.resource_path),
					"%s phase %d pattern %d loads from %s" %
					[def.id, i, j, pattern.resource_path])
				assert_not_null(load(pattern.resource_path),
					"%s phase %d pattern %d resource loads" % [def.id, i, j])
