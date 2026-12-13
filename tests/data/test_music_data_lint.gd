extends GutTest

const MUSIC_DIR := "res://data/music"
const SOUNDTRACK_FILE := "soundtrack.tres"
const SHARED_BOSS_PATH := "res://data/music/boss.tres"
const MIN_STREAM_LENGTH := 0.5
const LOOP_LENGTH_TOLERANCE := 0.05
const VALID_KINDS: Array[StringName] = [&"loop", &"sting"]
const LEVEL_BOSS_IDS: Array[String] = [
	"boss_neon_synthwave",
	"boss_hardsurface_pixel",
	"boss_blood_flesh",
	"boss_toon_cel",
	"boss_biomech",
]
const KNOWN_ISSUES: Array[String] = []


func _music_paths() -> Array[String]:
	var paths: Array[String] = []
	var files := Array(ResourceLoader.list_directory(MUSIC_DIR))
	files.sort()
	for file: String in files:
		if not file.ends_with(".tres") or file == SOUNDTRACK_FILE:
			continue
		paths.append(MUSIC_DIR.path_join(file))
	return paths


func test_every_music_def_loads_and_has_a_stream() -> void:
	var paths := _music_paths()
	assert_gt(paths.size(), 0, "music cue resources are discovered")
	for path: String in paths:
		var cue := load(path) as MusicDef
		assert_not_null(cue, "%s loads as a MusicDef" % path)
		if cue == null:
			continue
		var expected_id := path.get_file().get_basename()
		assert_ne(String(cue.id), "", "%s has a non-empty id" % path)
		assert_eq(String(cue.id), expected_id, "%s id matches its basename" % path)
		assert_true(VALID_KINDS.has(cue.kind), "%s kind is loop or sting" % path)
		assert_not_null(cue.stream, "%s has a stream" % path)
		if cue.stream != null:
			assert_gt(cue.stream.get_length(), MIN_STREAM_LENGTH,
				"%s stream is longer than 0.5 seconds" % path)


func test_loop_cues_have_bpm_and_bars() -> void:
	for path: String in _music_paths():
		var cue := load(path) as MusicDef
		assert_not_null(cue, "%s loads as a MusicDef" % path)
		if cue == null or not cue.is_loop():
			continue
		assert_gt(cue.bpm, 0.0, "%s has a positive bpm" % path)
		assert_gt(cue.bars, 0, "%s has a positive bar count" % path)
		if KNOWN_ISSUES.has(path.get_file().get_basename()):
			continue
		if cue.stream == null or cue.bpm <= 0.0 or cue.bars <= 0:
			continue
		var expected_length := float(cue.bars) * 4.0 * 60.0 / cue.bpm
		var actual_length := cue.stream.get_length()
		assert_almost_eq(actual_length, expected_length, expected_length * LOOP_LENGTH_TOLERANCE,
			"%s stream length is within five percent of its musical length" % path)


func test_each_level_boss_cue_is_distinct_and_not_the_shared_one() -> void:
	var shared := load(SHARED_BOSS_PATH) as MusicDef
	assert_not_null(shared, "the shared boss cue loads as a MusicDef")
	var seen_ids := {}
	var seen_streams := {}
	for boss_id: String in LEVEL_BOSS_IDS:
		var path := MUSIC_DIR.path_join(boss_id + ".tres")
		assert_true(ResourceLoader.exists(path), "%s exists" % path)
		if not ResourceLoader.exists(path):
			continue
		var cue := load(path) as MusicDef
		assert_not_null(cue, "%s loads as a MusicDef" % path)
		if cue == null:
			continue
		assert_eq(String(cue.id), boss_id, "%s keeps its own id" % path)
		assert_false(seen_ids.has(cue.id), "%s id differs from the other level boss ids" % path)
		seen_ids[cue.id] = true
		assert_ne(cue.resource_path, SHARED_BOSS_PATH, "%s is not the shared boss resource" % path)
		assert_not_null(cue.stream, "%s has a stream" % path)
		if cue.stream != null:
			assert_false(seen_streams.has(cue.stream),
				"%s stream differs from the other level boss streams" % path)
			seen_streams[cue.stream] = true
			if shared != null:
				assert_ne(cue.stream, shared.stream, "%s does not reuse the shared boss stream" % path)
	assert_eq(seen_ids.size(), LEVEL_BOSS_IDS.size(), "all five level boss cues have distinct ids")
	assert_eq(seen_streams.size(), LEVEL_BOSS_IDS.size(), "all five level boss cues have distinct streams")
