extends GutTest
## WIRE-12: Level 4 enemy defs point at their own toon art instead of the
## earlier-level stand-ins. Every def key must also resolve through the
## toon_cel skin from assets/level4 itself, with the frame count the PNG
## really has, so a missing file or a wrong strip size fails CI.

const SKIN_PATH := "res://data/art/toon_cel.tres"
const LEVEL_DIR := "res://assets/level4/"
const KEYS := {
	&"rubber_drone": "enemy_rubber_drone",
	&"ink_blot": "enemy_ink_blot",
	&"windup_toy": "enemy_windup_toy",
	&"paint_can": "enemy_paint_can",
	&"comic_bubble": "enemy_comic_bubble",
	&"balloon_bomber": "enemy_balloon_bomber",
	&"jelly_blob": "enemy_jelly_blob",
	&"crayon_sprinter": "enemy_crayon_sprinter",
	&"stamp_press": "enemy_stamp_press",
	&"pencil_dart": "enemy_pencil_dart",
	&"sticker_swarm": "enemy_sticker_swarm",
	&"eraser_block": "enemy_eraser_block",
	&"glue_gunner": "enemy_glue_gunner",
	&"scribble_wisp": "enemy_scribble_wisp",
	&"origami_crane": "enemy_origami_crane",
}
## Every level 4 enemy PNG is a single 48x44 frame (build_enemies_a..e.py).
const FRAME_COUNT := 1
const FRAME_SIZE := Vector2(48, 44)


func test_level4_enemies_use_their_own_keys() -> void:
	for id: StringName in KEYS:
		var path := "res://data/enemies/%s.tres" % id
		var def := load(path) as EnemyDef
		assert_not_null(def, "%s loads" % path)
		if def == null:
			continue
		assert_eq(def.id, id, "%s keeps its id" % path)
		assert_eq(def.sprite_key, KEYS[id], "%s uses its own art key" % id)


func test_level4_enemy_keys_resolve_in_level_dir() -> void:
	var skin := load(SKIN_PATH) as SkinDef
	assert_not_null(skin, "%s loads" % SKIN_PATH)
	if skin == null:
		return
	var key_map := skin.key_map
	assert_not_null(key_map, "toon_cel carries the level key map")
	skin.clear_cache()
	for id: StringName in KEYS:
		var key: String = KEYS[id]
		var entry := skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves" % key)
		if entry.is_empty():
			continue
		var resolved := String(entry.get("path", ""))
		assert_string_starts_with(resolved, LEVEL_DIR,
			"%s resolves from assets/level4, not a search dir or fallback" % key)
		assert_eq(int(entry.get("frames", 0)), FRAME_COUNT,
			"%s declares its real frame count" % key)
		assert_eq(entry.get("frame_size", Vector2.ZERO), FRAME_SIZE,
			"%s splits the PNG into 48x44 frames" % key)
		if key_map != null:
			assert_eq(key_map.frames_for(key), FRAME_COUNT,
				"level1_keys declares %s's frame count" % key)
