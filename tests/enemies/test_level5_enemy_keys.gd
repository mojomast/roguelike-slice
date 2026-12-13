extends GutTest
## WIRE-13: every level 5 (Hive Forge) enemy def uses its own sprite key, and
## that key resolves through the biomech art set to a file under
## assets/level5. The stand-in keys borrowed from earlier levels must be gone,
## and the key map must declare each file's real frame layout.

const ENEMY_DIR := "res://data/enemies"
const BIOMECH_PATH := "res://data/art/biomech.tres"
const LEVEL_ROOT := "res://assets/level5"

## The fifteen level 5 enemies; each intended key is "enemy_<id>".
const IDS: Array[StringName] = [
	&"piston_crawler",
	&"sinew_whip",
	&"chrome_wasp",
	&"nerve_spitter",
	&"bone_turret",
	&"forge_drone",
	&"coolant_leech",
	&"rivet_mine",
	&"gear_grinder",
	&"steam_vent",
	&"cable_snake",
	&"hive_cell",
	&"marrow_pump",
	&"slag_spitter",
	&"synapse_node",
]


func _def(id: StringName) -> EnemyDef:
	var path := ENEMY_DIR.path_join(String(id) + ".tres")
	var def := load(path) as EnemyDef
	assert_not_null(def, "%s loads" % path)
	return def


func test_level5_enemies_use_their_own_keys() -> void:
	for id: StringName in IDS:
		var def := _def(id)
		if def == null:
			continue
		assert_eq(def.sprite_key, "enemy_%s" % id,
			"%s names its own level 5 sprite key" % id)


func test_level5_enemy_keys_resolve_in_level_dir() -> void:
	var skin := load(BIOMECH_PATH) as SkinDef
	assert_not_null(skin, "%s loads" % BIOMECH_PATH)
	if skin == null:
		return
	skin.clear_cache()
	var prefix := LEVEL_ROOT + "/"
	for id: StringName in IDS:
		var def := _def(id)
		if def == null:
			continue
		var key := def.sprite_key
		var entry := skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves through %s" % [key, skin.id])
		if entry.is_empty():
			continue
		var path := String(entry["path"])
		assert_true(path.begins_with(prefix),
			"%s resolves inside %s (got %s)" % [key, LEVEL_ROOT, path])
		assert_true(path.ends_with("%s.png" % key), "%s resolves to its own PNG" % key)
		assert_true(skin.key_map.frame_counts.has(key),
			"%s declares a frame count in the key map" % key)
		assert_eq(int(entry["frames"]), int(skin.key_map.frames_for(key)),
			"%s uses its declared frame count" % key)
		for dir: String in skin.search_dirs:
			assert_false(path.begins_with(dir + "/"),
				"%s does not resolve from search dir %s" % [key, dir])
		var fallback := skin.fallback
		if fallback != null:
			var alt := fallback.lookup(key)
			if not alt.is_empty():
				assert_ne(path, String(alt["path"]),
					"%s does not resolve through the fallback" % key)
