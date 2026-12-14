extends GutTest
## WIRE-L3EX: the 16 level 3 blood extras ship bespoke single-frame art, so
## their defs name `enemy_<id>` and the blood_flesh art set draws that exact
## PNG from assets/level3. The borrowed-key table is retired, but the enemies'
## gameplay stats stay identical to main.

const SKIN_PATH := "res://data/art/blood_flesh.tres"
const LEVEL_DIR := "res://assets/level3/"
const KEYS := {
	&"antibody": "enemy_antibody",
	&"basophil": "enemy_basophil",
	&"bile_spitter": "enemy_bile_spitter",
	&"dendritic_cell": "enemy_dendritic_cell",
	&"eosinophil": "enemy_eosinophil",
	&"fibrin_weaver": "enemy_fibrin_weaver",
	&"lymph_node": "enemy_lymph_node",
	&"macrophage": "enemy_macrophage",
	&"mast_cell": "enemy_mast_cell",
	&"neutrophil": "enemy_neutrophil",
	&"parasite": "enemy_parasite",
	&"platelet_mine": "enemy_platelet_mine",
	&"prion": "enemy_prion",
	&"sickle_cell": "enemy_sickle_cell",
	&"tapeworm_head": "enemy_tapeworm_head",
	&"thrombus": "enemy_thrombus",
}
## Every level 3 blood extra PNG is a single frame at its authored size.
const FRAME_COUNT := 1

## Spot-check values copied from main before the key change.
const MAIN_STATS := {
	&"antibody": {"hp": 2.0, "pattern": &"antibody_dart"},
	&"thrombus": {"hp": 6.0, "pattern": &""},
	&"prion": {"hp": 1.0, "pattern": &""},
}


func _def(id: StringName) -> EnemyDef:
	var path := "res://data/enemies/%s.tres" % id
	var def := load(path) as EnemyDef
	assert_not_null(def, "%s loads" % path)
	return def


func test_blood_extras_name_their_own_keys() -> void:
	for id: StringName in KEYS:
		var def := _def(id)
		if def == null:
			continue
		assert_eq(def.id, id, "%s keeps its id" % id)
		assert_eq(def.sprite_key, KEYS[id], "%s uses its own art key" % id)


func test_blood_extra_keys_resolve_to_level3_art() -> void:
	var skin := load(SKIN_PATH) as SkinDef
	assert_not_null(skin, "%s loads" % SKIN_PATH)
	if skin == null:
		return
	assert_not_null(skin.key_map, "blood_flesh carries the level key map")
	skin.clear_cache()
	for id: StringName in KEYS:
		var key: String = KEYS[id]
		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves" % key)
		if entry.is_empty():
			continue
		var resolved := String(entry.get("path", ""))
		var expected := LEVEL_DIR + "enemy_%s.png" % id
		assert_eq(resolved, expected,
			"%s resolves to its own level 3 PNG, not a borrowed file" % key)
		assert_eq(int(entry.get("frames", 0)), FRAME_COUNT,
			"%s is a single frame" % key)
		var texture := entry.get("texture") as Texture2D
		assert_not_null(texture, "%s carries a real texture" % key)
		var real := SkinDef.load_png(expected)
		assert_not_null(real, "%s exists on disk" % expected)
		if texture != null and real != null:
			assert_eq(texture, real, "%s draws the real bespoke texture" % key)


func test_blood_extra_stats_unchanged() -> void:
	for id: StringName in MAIN_STATS:
		var def := _def(id)
		if def == null:
			continue
		var expected: Dictionary = MAIN_STATS[id]
		assert_almost_eq(def.hp, float(expected["hp"]), 0.001,
			"%s keeps its main hp" % id)
		var pattern: StringName = expected["pattern"]
		if pattern == &"":
			assert_true(def.patterns.is_empty(), "%s still has no patterns" % id)
		else:
			assert_eq(def.patterns.size(), 1, "%s still carries one pattern" % id)
			if def.patterns.size() == 1:
				assert_eq(def.patterns[0].id, pattern, "%s keeps its main pattern" % id)
