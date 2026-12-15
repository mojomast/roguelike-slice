extends GutTest
## EVO-ARCH-1: the four Program A/B proof resources form a valid catalog.


func test_four_proof_archetypes_load_with_two_evolutions_each() -> void:
	var library := ArchetypeLibrary.load_dir()
	var catalog_errors := library.validation_errors()
	assert_eq(catalog_errors.size(), 0, "\n".join(catalog_errors))
	var expected: Array[StringName] = [
		&"mirror_engine", &"solar_lance", &"graviton_well", &"chrono_fracture",
	]
	assert_eq(library.size(), expected.size(), "the proof catalog has exactly four archetypes")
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
