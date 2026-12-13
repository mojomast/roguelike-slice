extends GutTest

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const MAX_TICKS := 3600
const ENTRANCE_TICKS := 90
const DIFFICULTY_COUNT := 4
const SEED_COUNT := 2
const PHASE_HP_MARGIN := 0.01
const HP_EPSILON := 0.001

var _runs: Dictionary = {}
var _settings: Settings
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float
var _started_ms := 0


func before_all() -> void:
	_started_ms = Time.get_ticks_msec()


func after_all() -> void:
	print("TYP-SIM2 wall_ms=%d" % (Time.get_ticks_msec() - _started_ms))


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


func _cache_key(level_number: int, mid_boss: bool, difficulty: int, run_seed: int) -> String:
	return "%d:%d:%d:%d" % [level_number, int(mid_boss), difficulty, run_seed]


func _run(level_number: int, mid_boss: bool, difficulty: int, run_seed: int) -> Dictionary:
	var key := _cache_key(level_number, mid_boss, difficulty, run_seed)
	if not _runs.has(key):
		_runs[key] = _play(level_number, mid_boss, difficulty, run_seed)
	return _runs[key]


func _segment_for(level: LevelDef, trigger: TypingSegmentDef.Trigger) -> TypingSegmentDef:
	for candidate in level.stage.typing_segments:
		if candidate != null and candidate.trigger == trigger:
			return candidate
	return null


func _phase_target_fraction(def: BossDef, phase_index: int) -> float:
	if phase_index < 0 or phase_index >= def.phases.size():
		return 0.0
	return clampf(def.phases[phase_index].starts_below - PHASE_HP_MARGIN, 0.01, 0.99)


func _core_hitbox(boss: Entity) -> Hitbox:
	return boss.get_node_or_null(^"CoreHitbox") as Hitbox


func _play(level_number: int, mid_boss: bool, difficulty: int, run_seed: int) -> Dictionary:
	_settings.typing_difficulty = difficulty
	_settings.typing_segments_enabled = true
	var level: LevelDef = LEVELS[level_number - 1]
	var trigger := TypingSegmentDef.Trigger.MID_BOSS_PHASE if mid_boss else TypingSegmentDef.Trigger.BOSS_PHASE
	var segment := _segment_for(level, trigger)
	assert_not_null(segment, "level %d has its boss typing segment" % level_number)
	if segment == null:
		return {}
	var boss_def: BossDef = level.stage.mid_boss if mid_boss else level.stage.boss
	assert_not_null(boss_def, "level %d has its boss definition" % level_number)
	if boss_def == null:
		return {}
	var stage := StageDef.new()
	stage.id = &"typing_boss_sim"
	stage.display_name = "Typing Boss Sim"
	stage.duration = 30.0
	stage.scroll_speed = 0.0
	stage.typing_segments = [segment] as Array[TypingSegmentDef]
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(run_seed)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())
	world.begin_sector(stage, run.rules(), run.sector_rng(), run.sector)
	if mid_boss:
		world._spawn_mid_boss(boss_def)
	else:
		world._spawn_boss(boss_def)
	var boss: Entity = world.mid_boss if mid_boss else world.boss
	for _tick in ENTRANCE_TICKS:
		world.step(GameWorld.DT)
	var started: Array[Dictionary] = []
	var ended: Array[Dictionary] = []
	var death_events: Array[Dictionary] = []
	var phrase_words: Array[int] = [0]
	var on_started := func(id: StringName) -> void:
		started.append({
			"id": id,
			"lives": world.lives,
			"deaths": int(world.stats.deaths),
			"boss_hp": boss.health().hp,
		})
	var on_ended := func(id: StringName, stats: Dictionary) -> void:
		ended.append({"id": id, "stats": stats.duplicate()})
	var on_word := func(target_id: int, _word: String, _chips: int, _at: Vector2) -> void:
		if StringName(world.typing._boss_target_kind.get(target_id, &"")) == &"damage":
			phrase_words[0] += 1
	var on_died := func(at: Vector2, lives_left: int) -> void:
		death_events.append({
			"tick": world.tick_count,
			"at": at,
			"lives_left": lives_left,
			"segment": world.typing.segment_id(),
		})
	EventBus.typing_segment_started.connect(on_started)
	EventBus.typing_segment_ended.connect(on_ended)
	EventBus.typing_word_completed.connect(on_word)
	EventBus.player_died.connect(on_died)
	var health := boss.health()
	var amount := health.hp - health.max_hp * _phase_target_fraction(boss_def, segment.phase_index)
	if amount > 0.0:
		world._on_damage(_core_hitbox(boss), amount, boss.global_position)
	var used_ticks := 0
	for _tick in MAX_TICKS:
		world.step(GameWorld.DT)
		used_ticks += 1
		if not ended.is_empty():
			break
	EventBus.typing_segment_started.disconnect(on_started)
	EventBus.typing_segment_ended.disconnect(on_ended)
	EventBus.typing_word_completed.disconnect(on_word)
	EventBus.player_died.disconnect(on_died)
	var start: Dictionary = started[0] if not started.is_empty() else {}
	var end: Dictionary = ended[0] if not ended.is_empty() else {}
	var hp_after := 0.0
	if is_instance_valid(boss) and boss.health() != null:
		hp_after = boss.health().hp
	var result := {
		"level": level_number,
		"boss_kind": "mid" if mid_boss else "end",
		"boss": String(boss_def.display_name),
		"difficulty": difficulty,
		"seed": run_seed,
		"expected_id": segment.id,
		"started_id": StringName(start.get("id", &"")),
		"start_count": started.size(),
		"ended_id": StringName(end.get("id", &"")),
		"end_count": ended.size(),
		"lives_before": int(start.get("lives", world.lives)),
		"lives_after": world.lives,
		"deaths_before": int(start.get("deaths", int(world.stats.deaths))),
		"deaths_after": int(world.stats.deaths),
		"death_events": death_events,
		"phrase_words": phrase_words[0],
		"boss_hp_before": float(start.get("boss_hp", -1.0)),
		"boss_hp_after": hp_after,
		"boss_max_hp": health.max_hp,
		"stats": end.get("stats", {}),
		"ticks": used_ticks,
	}
	world.free()
	return result


func _label(result: Dictionary) -> String:
	return "level %d %s boss=%s difficulty=%d seed=%d" % [
		int(result.get("level", -1)), String(result.get("boss_kind", "?")),
		String(result.get("boss", "?")), int(result.get("difficulty", -1)), int(result.get("seed", -1))]


func _failures_for(result: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	if result.is_empty():
		failures.append("run did not produce a result")
		return failures
	var label := _label(result)
	if int(result.start_count) != 1 or result.started_id != result.expected_id:
		failures.append("%s start count=%d id=%s expected=%s" % [
			label, int(result.start_count), str(result.started_id), str(result.expected_id)])
	if int(result.end_count) != 1 or result.ended_id != result.expected_id:
		failures.append("%s end count=%d id=%s expected=%s ticks=%d" % [
			label, int(result.end_count), str(result.ended_id), str(result.expected_id), int(result.ticks)])
	if int(result.lives_after) != int(result.lives_before):
		failures.append("%s lives %d -> %d trace=%s" % [
			label, int(result.lives_before), int(result.lives_after), str(result.death_events)])
	if int(result.deaths_after) != int(result.deaths_before):
		failures.append("%s deaths %d -> %d trace=%s" % [
			label, int(result.deaths_before), int(result.deaths_after), str(result.death_events)])
	var stats: Dictionary = result.stats
	if int(result.phrase_words) < 1 or int(stats.get("words", 0)) < 1:
		failures.append("%s phrase_words=%d stats=%s" % [label, int(result.phrase_words), str(stats)])
	if float(result.boss_hp_after) >= float(result.boss_hp_before) - HP_EPSILON:
		failures.append("%s boss hp %.4f -> %.4f stats=%s" % [
			label, float(result.boss_hp_before), float(result.boss_hp_after), str(stats)])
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
			print("TYP-SIM2 %s difficulty=%d runs=%d words_avg=%.3f mistakes_avg=%.3f" % [
				label, difficulty, count, float(words) / count, float(mistakes) / count])


func _check_matrix(mid_boss: bool) -> void:
	var failures: Array[String] = []
	var results: Array[Dictionary] = []
	for level_number in range(1, LEVELS.size() + 1):
		for difficulty in DIFFICULTY_COUNT:
			for run_seed in SEED_COUNT:
				var result := _run(level_number, mid_boss, difficulty, run_seed)
				results.append(result)
				failures.append_array(_failures_for(result))
	_print_averages("mid" if mid_boss else "end", results)
	assert_true(failures.is_empty(), "\n".join(failures))


func test_mid_boss_typing_phases_are_safe_at_every_difficulty() -> void:
	_check_matrix(true)


func test_end_boss_typing_phases_are_safe_at_every_difficulty() -> void:
	_check_matrix(false)


func test_typing_boss_sim_is_deterministic() -> void:
	var first := _run(1, true, 2, 0)
	var replay := _play(1, true, 2, 0)
	assert_eq(first.get("stats", {}), replay.get("stats", {}),
		"level 1 mid boss seed 0 emits identical stats twice at Medium")
