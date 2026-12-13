extends GutTest
## LevelDef integrity: every shipped level points at data that loads, ids are
## unique, the library plays them in level-number order, and the boss warning
## lands inside the level's playable stage. Tracked levels derive their boss
## time from the track's boss arena (LevelTrackDef.compose_stage); tiled levels
## use the stage's own wave duration.

func after_each() -> void:
	LevelLibrary.reset()


func test_every_level_has_a_unique_id() -> void:
	var levels := LevelLibrary.all()
	assert_gt(levels.size(), 0, "shipped levels exist")
	var ids := {}
	for level: LevelDef in levels:
		assert_false(String(level.id).is_empty(), "level has an id")
		assert_false(ids.has(level.id), "level id '%s' is unique" % level.id)
		ids[level.id] = true


func test_library_order_matches_level_numbers() -> void:
	var levels := LevelLibrary.all()
	for i in levels.size():
		var level := levels[i]
		assert_eq(level.order, i + 1,
			"%s plays at order %d" % [level.id, i + 1])
		assert_eq(String(level.id), "level_%d" % (i + 1),
			"level at position %d is named level_%d" % [i, i + 1])
		if i > 0:
			assert_gte(level.order, levels[i - 1].order,
				"%s stays in library order" % level.id)


func test_track_references_load() -> void:
	var checked := 0
	for level: LevelDef in LevelLibrary.all():
		assert_not_null(level.stage, "%s references a stage" % level.id)
		if level.track == null:
			continue
		checked += 1
		assert_false(level.track.resource_path.is_empty(),
			"%s track has a resource path" % level.id)
		assert_true(ResourceLoader.exists(level.track.resource_path),
			"%s track exists at %s" % [level.id, level.track.resource_path])
		assert_gt(level.track.segments.size(), 0,
			"%s track has segments" % level.id)
		assert_eq(level.track.validate(), PackedStringArray(),
			"%s track validates cleanly" % level.id)
	assert_gt(checked, 0, "at least one shipped level uses a track")


func test_boss_time_is_inside_stage_duration() -> void:
	for level: LevelDef in LevelLibrary.all():
		var stage := level.stage
		assert_not_null(stage, "%s has a stage" % level.id)
		if stage == null:
			continue
		assert_not_null(stage.boss, "%s names a boss" % level.id)
		assert_gt(stage.duration, 0.0,
			"%s stage has a positive duration" % level.id)
		if stage.mid_boss != null:
			assert_gt(stage.mid_boss_time, 0.0,
				"%s mid-boss time is positive" % level.id)
			assert_lt(stage.mid_boss_time, stage.duration,
				"%s mid-boss at %.2fs arrives inside the %.2fs stage"
					% [level.id, stage.mid_boss_time, stage.duration])

		var boss_time := _boss_time(level)
		var stage_time := _stage_playtime(level)
		assert_true(is_finite(boss_time),
			"%s boss time is finite" % level.id)
		assert_gt(boss_time, 0.0, "%s boss time is positive" % level.id)
		assert_true(is_finite(stage_time),
			"%s playable duration is finite" % level.id)
		assert_lt(boss_time, stage_time,
			"%s boss warning at %.2fs lands inside the %.2fs stage"
				% [level.id, boss_time, stage_time])


## When the boss warning starts, in seconds into the stage.
func _boss_time(level: LevelDef) -> float:
	if level.track != null:
		return level.track.compose_stage(level.stage).duration
	return level.stage.duration


## How long the level stays playable, including the warning before the boss.
func _stage_playtime(level: LevelDef) -> float:
	if level.track != null:
		return level.track.time_at_distance(level.track.max_distance(),
			level.stage.scroll_speed)
	return level.stage.duration + maxf(level.stage.boss_warning_time, 0.0)
