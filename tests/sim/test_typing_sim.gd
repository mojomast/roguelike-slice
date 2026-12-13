extends GutTest

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const SEGMENT_END_SLACK_SECONDS := 5.0
const DIFFICULTY_COUNT := 4
const LEVEL_ONE_SEED_COUNT := 8
const OTHER_LEVEL_SEED_COUNT := 4

var _runs: Dictionary = {}
var _settings: Settings
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float


func before_each() -> void:
	_settings = Settings.instance()
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed


func _cache_key(level_number: int, difficulty: int, run_seed: int) -> String:
	return "%d:%d:%d" % [level_number, difficulty, run_seed]


func _run(level_number: int, difficulty: int, run_seed: int) -> Dictionary:
	var key := _cache_key(level_number, difficulty, run_seed)
	if not _runs.has(key):
		_runs[key] = _play(level_number, difficulty, run_seed)
	return _runs[key]


func _play(level_number: int, difficulty: int, run_seed: int) -> Dictionary:
	_settings.typing_difficulty = difficulty
	_settings.typing_segments_enabled = true
	var level: LevelDef = LEVELS[level_number - 1]
	var first_segment: TypingSegmentDef = null
	for candidate in level.stage.typing_segments:
		if candidate != null and candidate.trigger == TypingSegmentDef.Trigger.TIME:
			first_segment = candidate
			break
	assert_not_null(first_segment, "level %d has a TIME typing segment" % level_number)
	if first_segment == null:
		return {}
	var segment := first_segment.duplicate() as TypingSegmentDef
	segment.at_time = 1.0
	var stage := level.stage.duplicate() as StageDef
	stage.typing_segments = [segment] as Array[TypingSegmentDef]
	stage.typing_grace_time = 0.0
	var segment_start := maxf(stage.typing_grace_time, segment.at_time)
	var max_ticks := int(ceil((segment_start + segment.duration + SEGMENT_END_SLACK_SECONDS) / GameWorld.DT))

	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(run_seed)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())
	var lives_before := world.lives
	var deaths_before := int(world.stats.deaths)
	var ended: Array[Dictionary] = []
	var on_ended := func(id: StringName, stats: Dictionary) -> void:
		ended.append({
			"id": id,
			"stats": stats.duplicate(),
			"elapsed": float(world.typing._elapsed),
		})
	var death_events: Array[Dictionary] = []
	var on_died := func(at: Vector2, lives_left: int) -> void:
		var distances: Array[float] = []
		for carrier in world.typing.carriers:
			distances.append(carrier.distance_to(world.player.global_position))
		death_events.append({
			"tick": world.tick_count,
			"state": int(world.typing._state),
			"elapsed": float(world.typing._elapsed),
			"at": at,
			"ship": world.player.global_position,
			"lives_left": lives_left,
			"glyphs": world.typing.glyph_shots.count(),
			"carrier_distances": distances,
		})
	EventBus.typing_segment_ended.connect(on_ended)
	EventBus.player_died.connect(on_died)
	world.begin_sector(stage, run.rules(), run.sector_rng(), run.sector, level.track)
	for _tick in max_ticks:
		world.step(GameWorld.DT)
		if not ended.is_empty():
			break
	EventBus.typing_segment_ended.disconnect(on_ended)
	EventBus.player_died.disconnect(on_died)

	var end_stats: Dictionary = {}
	var ended_id: StringName = &""
	var ending_elapsed := -1.0
	if not ended.is_empty():
		end_stats = ended[0]["stats"]
		ended_id = ended[0]["id"]
		ending_elapsed = float(ended[0]["elapsed"])
	var result := {
		"level": level_number,
		"difficulty": difficulty,
		"seed": run_seed,
		"expected_id": segment.id,
		"ended_id": ended_id,
		"end_count": ended.size(),
		"duration": segment.duration,
		"ending_elapsed": ending_elapsed,
		"lives_before": lives_before,
		"lives_after": world.lives,
		"deaths_before": deaths_before,
		"deaths_after": int(world.stats.deaths),
		"death_events": death_events,
		"stats": end_stats,
		"ticks": world.tick_count,
	}
	world.free()
	return result


func _failures_for(result: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	if result.is_empty():
		failures.append("run did not produce a result")
		return failures
	var label := "level %d difficulty %d seed %d" % [
		int(result.level), int(result.difficulty), int(result.seed)]
	if int(result.end_count) != 1:
		failures.append("%s emitted %d segment endings" % [label, int(result.end_count)])
	if result.ended_id != result.expected_id:
		failures.append("%s ended %s instead of %s" % [label, result.ended_id, result.expected_id])
	var elapsed := float(result.ending_elapsed)
	var duration := float(result.duration)
	if elapsed + 0.0001 < duration or elapsed > duration + GameWorld.DT + 0.0001:
		failures.append("%s ended at %.4f s instead of its %.4f s duration" % [label, elapsed, duration])
	if int(result.lives_after) != int(result.lives_before):
		failures.append("%s lives changed from %d to %d" % [
			label, int(result.lives_before), int(result.lives_after)])
	if int(result.deaths_after) != int(result.deaths_before):
		failures.append("%s deaths changed from %d to %d; trace=%s" % [
			label, int(result.deaths_before), int(result.deaths_after), str(result.death_events)])
	var stats: Dictionary = result.stats
	if int(stats.get("words", 0)) < 3:
		failures.append("%s completed only %d words" % [label, int(stats.get("words", 0))])
	return failures


func _print_averages(label: String, results: Array) -> void:
	for difficulty in DIFFICULTY_COUNT:
		var count := 0
		var words := 0
		var mistakes := 0
		for item in results:
			var result: Dictionary = item
			if int(result.get("difficulty", -1)) != difficulty:
				continue
			var stats: Dictionary = result.get("stats", {})
			words += int(stats.get("words", 0))
			mistakes += int(stats.get("mistakes", 0))
			count += 1
		if count > 0:
			print("TYP-SIM %s difficulty=%d runs=%d words_avg=%.3f mistakes_avg=%.3f" % [
				label, difficulty, count, float(words) / count, float(mistakes) / count])


func test_level1_first_segment_is_safe_at_every_difficulty() -> void:
	var failures: Array[String] = []
	var results: Array[Dictionary] = []
	for difficulty in DIFFICULTY_COUNT:
		for run_seed in LEVEL_ONE_SEED_COUNT:
			var result := _run(1, difficulty, run_seed)
			results.append(result)
			failures.append_array(_failures_for(result))
	_print_averages("level_1", results)
	assert_true(failures.is_empty(), "\n".join(failures))


func test_levels_2_to_5_first_segments_are_safe_at_every_difficulty() -> void:
	var failures: Array[String] = []
	var results: Array[Dictionary] = []
	for level_number in range(2, 6):
		for difficulty in DIFFICULTY_COUNT:
			for run_seed in OTHER_LEVEL_SEED_COUNT:
				var result := _run(level_number, difficulty, run_seed)
				results.append(result)
				failures.append_array(_failures_for(result))
	_print_averages("levels_2_to_5", results)
	assert_true(failures.is_empty(), "\n".join(failures))


func test_typing_sim_is_deterministic() -> void:
	for difficulty in DIFFICULTY_COUNT:
		var first := _run(1, difficulty, 0)
		var replay := _play(1, difficulty, 0)
		assert_eq(first.get("stats", {}), replay.get("stats", {}),
			"level 1 seed 0 stats match at difficulty %d" % difficulty)
	_print_averages("all_cached", _runs.values())
