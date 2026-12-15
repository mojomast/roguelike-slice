extends GutTest
## EVO-ARCH-1: the four Program A/B proof resources form a valid catalog.


func test_four_proof_archetypes_load_with_two_evolutions_each() -> void:
	var library := ArchetypeLibrary.load_dir()
	var catalog_errors := library.validation_errors()
	assert_eq(catalog_errors.size(), 0, "\n".join(catalog_errors))
	var expected: Array[StringName] = [
		&"mirror_engine", &"solar_lance", &"graviton_well", &"chrono_fracture",
	]
	assert_gte(library.size(), expected.size(), "the catalog keeps at least the four proof archetypes")
	for id in expected:
		var def := library.get_def(id)
		assert_not_null(def, "%s loads by id" % id)
		if def == null:
			continue
		var def_errors := def.validate()
		assert_eq(def_errors.size(), 0, "\n".join(def_errors))
		assert_gte(def.evolutions.size(), 2, "%s has at least two evolutions" % id)
		assert_true(def.is_compatible_with(def), "%s is self-compatible" % id)
		var evolution_ids := {}
		for evolution in def.evolutions:
			for key in ["id", "name", "requires", "effect_summary", "params"]:
				assert_true(evolution.has(key), "%s evolution has %s" % [id, key])
			var evolution_id := StringName(String(evolution.get("id", "")))
			assert_false(evolution_ids.has(evolution_id), "%s evolution ids are unique" % id)
			evolution_ids[evolution_id] = true
			assert_ne(String(evolution.get("name", "")), "", "%s evolution has an original name" % id)
	assert_true(library.get_def(&"mirror_engine").mechanic_summary.contains("ProjectileClass ABSORBABLE/REFLECTABLE"),
		"Mirror Engine names the future projectile-class contract without depending on its code")


func test_every_catalog_archetype_is_valid_with_unique_ids() -> void:
	## Coordinator rule: new archetypes (A01, A05-A12) may join data/archetypes/ only
	## if each one validates on its own, keeps a unique id, has two or more evolutions
	## and is self-compatible. This replaces the old exactly-four size check.
	var library := ArchetypeLibrary.load_dir()
	assert_eq(library.validation_errors().size(), 0, "\n".join(library.validation_errors()))
	var seen := {}
	for def in library.all():
		assert_false(seen.has(def.id), "%s id is unique" % def.id)
		seen[def.id] = true
		var def_errors := def.validate()
		assert_eq(def_errors.size(), 0, "%s: %s" % [def.id, "\n".join(def_errors)])
		assert_gte(def.evolutions.size(), 2, "%s has at least two evolutions" % def.id)
		assert_true(def.is_compatible_with(def), "%s is self-compatible" % def.id)
	assert_eq(seen.size(), library.size(), "every catalog entry is listed exactly once")
	assert_eq(library.ids().size(), library.size(), "ids() matches the catalog size")
