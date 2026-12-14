extends GutTest
## WIRE-SMOKE: every level ships a smoke_puff strip, so the medium and boss
## explosions carry one flipbook that draws it as a lingering grey puff
## behind the flash. The art lookup goes through each level's own art set.

const MEDIUM_PATH := "res://data/vfx/defs/explode_medium.tres"
const BOSS_PATH := "res://data/vfx/defs/explode_boss.tres"
const SMOKE_KEY := "smoke_puff"
const SMOKE_FRAMES := 6
const LEVEL_1_PATH := "res://data/levels/level_1.tres"
const LEVEL_2_PATH := "res://data/levels/level_2.tres"
const LEVEL_3_PATH := "res://data/levels/level_3.tres"
const LEVEL_4_PATH := "res://data/levels/level_4.tres"
const LEVEL_5_PATH := "res://data/levels/level_5.tres"


func test_explode_medium_has_smoke_puff_flipbook() -> void:
	_assert_smoke_flipbook(MEDIUM_PATH)


func test_explode_boss_has_smoke_puff_flipbook() -> void:
	_assert_smoke_flipbook(BOSS_PATH)


func test_smoke_puff_resolves_in_every_level_art_set() -> void:
	for path: String in [LEVEL_1_PATH, LEVEL_2_PATH, LEVEL_3_PATH, LEVEL_4_PATH, LEVEL_5_PATH]:
		var level := load(path) as LevelDef
		assert_not_null(level, "%s loads" % path)
		if level == null:
			continue
		assert_not_null(level.art, "%s has an art set" % path)
		if level.art == null:
			continue
		level.art.clear_cache()
		var entry: Dictionary = level.art.lookup(SMOKE_KEY)
		assert_false(entry.is_empty(), "%s resolves %s" % [path, SMOKE_KEY])
		if entry.is_empty():
			continue
		assert_true(entry.get("texture") is Texture2D,
			"%s returns a real %s texture" % [path, SMOKE_KEY])
		assert_eq(int(entry.get("frames", 0)), SMOKE_FRAMES,
			"%s plays %s at %d frames" % [path, SMOKE_KEY, SMOKE_FRAMES])


func test_existing_explosion_blocks_kept() -> void:
	var medium := load(MEDIUM_PATH) as VfxDef
	var boss := load(BOSS_PATH) as VfxDef
	assert_not_null(medium, "%s loads" % MEDIUM_PATH)
	assert_not_null(boss, "%s loads" % BOSS_PATH)
	if medium == null or boss == null:
		return
	assert_eq(medium.blocks.size(), 13, "explode_medium keeps its 12 blocks plus smoke")
	assert_eq(boss.blocks.size(), 18, "explode_boss keeps its 17 blocks plus smoke")


func _assert_smoke_flipbook(path: String) -> void:
	var def := load(path) as VfxDef
	assert_not_null(def, "%s loads" % path)
	if def == null:
		return
	var found: Array[VfxBlockDef] = []
	for b: VfxBlockDef in def.blocks:
		if b.block == &"flipbook" and String(b.params.get("key", "")) == SMOKE_KEY:
			found.append(b)
	assert_eq(found.size(), 1, "%s has exactly one %s flipbook" % [path, SMOKE_KEY])
	if found.is_empty():
		return
	var smoke := found[0]
	assert_eq(String(smoke.params.get("blend", "")), "mix", "%s smoke blend" % path)
	assert_lte(float(smoke.params.get("duration", 0.0)), def.lifetime,
		"%s smoke fits the effect lifetime" % path)
