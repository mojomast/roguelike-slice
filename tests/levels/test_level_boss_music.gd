extends GutTest
## WIRE-MUSBOSS: every shipped level points its boss phase at a boss loop of
## its own, and the MusicDirector resolves that cue for the active level.

## Level id -> the boss loop it must play (data/music/<id>.tres).
const LEVEL_BOSS := {
	&"level_1": &"boss_neon_synthwave",
	&"level_2": &"boss_hardsurface_pixel",
	&"level_3": &"boss_blood_flesh",
	&"level_4": &"boss_toon_cel",
	&"level_5": &"boss_biomech",
}
const SHARED_BOSS_PATH := "res://data/music/boss.tres"

var _md: MusicDirector


func after_each() -> void:
	LevelLibrary.reset()


func test_every_level_has_its_own_boss_music() -> void:
	var seen := {}
	for level_id: StringName in LEVEL_BOSS:
		var level := LevelLibrary.by_id(level_id)
		assert_not_null(level, "%s is a shipped level" % level_id)
		if level == null:
			continue
		var cue := level.boss_music
		assert_not_null(cue, "%s sets boss_music" % level_id)
		if cue == null:
			continue
		assert_eq(cue.id, LEVEL_BOSS[level_id], "%s plays its own boss loop" % level_id)
		assert_ne(cue.resource_path, SHARED_BOSS_PATH,
			"%s does not reuse the shared boss cue" % level_id)
		assert_eq(cue.validate(), PackedStringArray(), "%s boss cue validates" % level_id)
		assert_false(seen.has(cue.resource_path),
			"%s boss cue is distinct from the other levels" % level_id)
		seen[cue.resource_path] = true
	assert_eq(seen.size(), LEVEL_BOSS.size(), "all five levels have different boss loops")


func test_music_director_plays_level_boss_music() -> void:
	_md = MusicDirector.new()
	add_child_autofree(_md)
	for level_id: StringName in LEVEL_BOSS:
		var level := LevelLibrary.by_id(level_id)
		assert_not_null(level, "%s is a shipped level" % level_id)
		if level == null:
			continue
		LevelLibrary.activate(level)
		var cue := _md.boss_music()
		assert_not_null(cue, "%s boss loop resolves" % level_id)
		if cue == null:
			continue
		assert_eq(cue, level.boss_music,
			"MusicDirector returns %s's boss loop" % level_id)
		assert_eq(cue.id, LEVEL_BOSS[level_id], "the resolved cue is %s" % level_id)
	LevelLibrary.activate(null)
	assert_eq(_md.boss_music(), _md.soundtrack.boss,
		"no active level falls back to the soundtrack's shared boss cue")
