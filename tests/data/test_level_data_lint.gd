extends GutTest
## TST-35 read-only level data lint: every data/levels/level_*.tres loads as a
## LevelDef and names at least one stage that loads, every stage and level
## music cue and boss reference (when set) resolves as its typed resource, and
## each data/stages/*.tres keeps its raw wave list in non-decreasing spawn time
## order.
##
## Stages 1-4 append their extra waves after the original block, so the raw
## arrays are not in spawn order even though StageDirector sorts them by time.
## They are exempted here (docs/progress/TST-35.md) rather than editing data.

const LEVELS_DIR := "res://data/levels"
const STAGES_DIR := "res://data/stages"
const LEVEL_FILE_PREFIX := "level_"
const RESOURCE_SUFFIX := ".tres"
## Stage file stems (e.g. "stage_1") whose raw waves are known to be out of
## order in the shipped data. Documented in docs/progress/TST-35.md.
const KNOWN_ISSUES: Array[String] = ["stage_1", "stage_2", "stage_3", "stage_4"]


func test_every_level_def_loads_and_names_its_stages() -> void:
	var paths := _files(LEVELS_DIR, LEVEL_FILE_PREFIX)
	assert_gt(paths.size(), 0, "data/levels ships level_*.tres files")
	for path: String in paths:
		var level := load(path) as LevelDef
		assert_not_null(level, "%s loads as a LevelDef" % path)
		if level == null:
			continue
		assert_ne(String(level.id), "", "%s has an id" % path)
		assert_not_null(level.stage, "%s names a stage" % level.id)
		if level.stage == null:
			continue
		_assert_on_disk(level.stage, "%s stage" % level.id)
		if level.stage.resource_path.is_empty():
			continue
		var stage := load(level.stage.resource_path) as StageDef
		assert_not_null(stage, "%s stage %s loads as a StageDef" %
			[level.id, level.stage.resource_path])
		if stage != null:
			assert_ne(String(stage.id), "", "%s stage has an id" % level.id)


func test_every_level_stage_music_and_boss_resolve() -> void:
	var music_checked := 0
	var boss_checked := 0

	for path: String in _files(LEVELS_DIR, LEVEL_FILE_PREFIX):
		var level := load(path) as LevelDef
		assert_not_null(level, "%s loads as a LevelDef" % path)
		if level == null:
			continue
		music_checked += _check_music(level.music, "%s music" % level.id)
		music_checked += _check_music(level.boss_music, "%s boss_music" % level.id)
		if level.track != null:
			for i in level.track.segments.size():
				var segment: SegmentDef = level.track.segments[i]
				if segment == null:
					continue
				music_checked += _check_music(segment.music,
					"%s segment %s music" % [level.id, segment.id])

	for path: String in _files(STAGES_DIR, ""):
		var stage := load(path) as StageDef
		assert_not_null(stage, "%s loads as a StageDef" % path)
		if stage == null:
			continue
		boss_checked += _check_boss(stage.boss, "%s boss" % stage.id, true)
		boss_checked += _check_boss(stage.mid_boss, "%s mid_boss" % stage.id, false)
		for i in stage.extra_mid_bosses.size():
			boss_checked += _check_boss(stage.extra_mid_bosses[i],
				"%s extra_mid_boss %d" % [stage.id, i], false)

	assert_gt(music_checked, 0, "at least one level or stage music cue is set")
	assert_gt(boss_checked, 0, "at least one stage names a boss")


func test_stage_waves_are_time_ordered() -> void:
	var paths := _files(STAGES_DIR, "")
	assert_gt(paths.size(), 0, "data/stages ships stage files")
	var checked := 0
	for path: String in paths:
		var stage := load(path) as StageDef
		assert_not_null(stage, "%s loads as a StageDef" % path)
		if stage == null:
			continue
		if path.get_file().get_basename() in KNOWN_ISSUES:
			continue
		checked += 1
		assert_gt(stage.waves.size(), 0, "%s has waves" % stage.id)
		for i in range(1, stage.waves.size()):
			var prev: WaveDef = stage.waves[i - 1]
			var cur: WaveDef = stage.waves[i]
			assert_not_null(prev, "%s wave %d is authored" % [stage.id, i - 1])
			assert_not_null(cur, "%s wave %d is authored" % [stage.id, i])
			if prev == null or cur == null:
				continue
			assert_gte(cur.time, prev.time,
				"%s wave %d (%.2fs) stays after wave %d (%.2fs)" %
				[stage.id, i, cur.time, i - 1, prev.time])
	assert_gt(checked, 0, "at least one stage has time-ordered raw waves")


func _files(dir: String, prefix: String) -> Array[String]:
	var out: Array[String] = []
	for file: String in DirAccess.get_files_at(dir):
		if not file.begins_with(prefix) or not file.ends_with(RESOURCE_SUFFIX):
			continue
		out.append(dir.path_join(file))
	out.sort()
	return out


func _assert_on_disk(res: Resource, context: String) -> void:
	assert_false(res.resource_path.is_empty(), "%s has a resource path" % context)
	if res.resource_path.is_empty():
		return
	assert_true(ResourceLoader.exists(res.resource_path),
		"%s exists at %s" % [context, res.resource_path])


func _check_music(def: MusicDef, context: String) -> int:
	if def == null:
		return 0
	assert_false(def.resource_path.is_empty(), "%s has a resource path" % context)
	if def.resource_path.is_empty():
		return 1
	assert_true(ResourceLoader.exists(def.resource_path),
		"%s exists at %s" % [context, def.resource_path])
	assert_not_null(load(def.resource_path) as MusicDef,
		"%s loads as a MusicDef" % context)
	return 1


func _check_boss(def: BossDef, context: String, required: bool) -> int:
	if def == null:
		if required:
			fail_test("%s is set" % context)
		return 0
	assert_false(def.resource_path.is_empty(), "%s has a resource path" % context)
	if def.resource_path.is_empty():
		return 1
	assert_true(ResourceLoader.exists(def.resource_path),
		"%s exists at %s" % [context, def.resource_path])
	assert_not_null(load(def.resource_path) as BossDef,
		"%s loads as a BossDef" % context)
	return 1
