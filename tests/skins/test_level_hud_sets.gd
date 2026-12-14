extends GutTest
## WIRE-HUDS: every level draws its own HUD art set when one exists.
##
## Each level 1-5 must resolve the six hud_* keys through its own art set, so a
## bespoke ui_hud folder wins over the shared level 1 set. Levels whose own
## folder has not landed yet fall back to the level 1 file; the expectation is
## derived from what is on disk, so the test switches over automatically when
## the art appears. Non-HUD keys must keep their previous resolution.

const HUD_KEYS: Array[String] = [
	"hud_frame",
	"hud_power_bar",
	"hud_power_slot_lit",
	"hud_life_icon",
	"hud_boss_bar_frame",
	"hud_boss_bar_fill",
]
const LEVEL_COUNT := 5
const LEVEL1_HUD_DIR := "res://assets/level1/ui_hud/"

## Level 2 keys that are not HUD art, snapshotted from main: the level 2 set
## must keep resolving these to the same files while the HUD keys are wired.
const LEVEL2_NON_HUD_PATHS := {
	"bg_layer_0": "res://assets/auditions/hardsurface_pixel/bg_layer_far.png",
	"bg_layer_1": "res://assets/auditions/hardsurface_pixel/bg_layer_mid.png",
	"bg_layer_2": "res://assets/auditions/hardsurface_pixel/bg_layer_near.png",
	"bg_l2b_far": "res://assets/level2/boss_bg/far.png",
	"bg_l2b_mid": "res://assets/level2/boss_bg/mid.png",
	"bg_l2b_near": "res://assets/level2/boss_bg/near.png",
	"boss_dreadnought": "res://assets/level2/boss_dreadnought.png",
	"boss_gatekeeper": "res://assets/level2/boss_gatekeeper.png",
	"enemy_bomber": "res://assets/level2/enemy_bomber.png",
	"enemy_dart": "res://assets/auditions/hardsurface_pixel/enemy_drone.png",
	"enemy_turret": "res://assets/auditions/hardsurface_pixel/enemy_gunship.png",
}


## Expected path for a HUD key: the level's own ui_hud PNG when it exists on
## disk, otherwise the level 1 file.
static func expected_hud_path(level_number: int, key: String) -> String:
	var own := "res://assets/level%d/ui_hud/%s.png" % [level_number, key]
	if FileAccess.file_exists(own):
		return own
	return LEVEL1_HUD_DIR + key + ".png"


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _activate_level(level_number: int) -> bool:
	var level := LevelLibrary.by_id(StringName("level_%d" % level_number))
	assert_not_null(level, "level %d exists" % level_number)
	if level == null:
		return false
	assert_not_null(level.art, "level %d has an art set" % level_number)
	LevelLibrary.activate(level)
	assert_eq(LevelLibrary.current(), level, "level %d is active" % level_number)
	return true


func test_each_level_hud_resolves_to_own_set() -> void:
	var failures: Array[String] = []
	var checked := 0
	for level_number in range(1, LEVEL_COUNT + 1):
		if not _activate_level(level_number):
			continue
		for key in HUD_KEYS:
			var expected := expected_hud_path(level_number, key)
			var entry := SkinLibrary.lookup(key)
			var got := String(entry.get("path", ""))
			checked += 1
			if got != expected:
				failures.append("level %d %s: got '%s', expected '%s'" % [
					level_number, key, got, expected])
	assert_eq(failures, [] as Array[String], "every level HUD key resolves to its own set: %s" % [
		"; ".join(failures)])
	assert_eq(checked, LEVEL_COUNT * HUD_KEYS.size(), "all level x key pairs were checked")


func test_non_hud_keys_unchanged_level2() -> void:
	var skin := load("res://data/art/hardsurface_pixel.tres") as SkinDef
	assert_not_null(skin, "hardsurface_pixel art set loads")
	if skin == null:
		return
	skin.clear_cache()
	assert_lte(LEVEL2_NON_HUD_PATHS.size(), 12, "the snapshot stays small")
	for key: String in LEVEL2_NON_HUD_PATHS:
		var expected := String(LEVEL2_NON_HUD_PATHS[key])
		var entry := skin.lookup(key)
		assert_false(entry.is_empty(), "%s still resolves through level 2" % key)
		if entry.is_empty():
			continue
		assert_eq(String(entry.get("path", "")), expected, "%s keeps its main resolution" % key)
