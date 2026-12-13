extends GutTest
## TYP-GRACE contract: the first level opens with a configurable typing grace
## window. No hybrid TIME segment or boss typing phase starts inside it, boss
## phases that trigger inside it are consumed as skips, and Type Pew ignores it.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const STAGE_1: StageDef = preload("res://data/stages/stage_1.tres")
const STAGE_1_TIME: TypingSegmentDef = preload("res://data/typing/segments/l1_time.tres")
const GATEKEEPER: BossDef = preload("res://data/bosses/gatekeeper.tres")
const MID_SEGMENT: TypingSegmentDef = preload("res://data/typing/segments/l1_mid_boss.tres")
const COMMON_BANK: WordBankDef = preload("res://data/typing/words/common.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const TMP_PATH := "user://test_typing_grace_settings.cfg"
const TYPE_RUN_SEGMENT := &"type_pew_waves"


class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


var _settings: Settings
var _old_path: String
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_settings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)
	_settings.typing_difficulty = 2
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _time_segment(id: StringName, at_time: float, duration: float) -> TypingSegmentDef:
	var segment := TypingSegmentDef.new()
	segment.id = id
	segment.trigger = TypingSegmentDef.Trigger.TIME
	segment.at_time = at_time
	segment.duration = duration
	segment.word_bank = COMMON_BANK
	segment.roster = [DART] as Array[EnemyDef]
	segment.max_live_words = 1
	segment.glyph_shot_rate = 0.0
	return segment


func _stage(grace: float, segments: Array[TypingSegmentDef]) -> StageDef:
	var stage := StageDef.new()
	stage.id = &"typing_grace_test"
	stage.display_name = "Typing Grace Test"
	stage.duration = 40.0
	stage.scroll_speed = 0.0
	stage.typing_grace_time = grace
	stage.typing_segments = segments
	return stage


func _make_world(stage: StageDef, intent: Variant = null, typing_run := false,
		seed := 1234) -> GameWorld:
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	var source: Variant = intent if intent != null else QuietIntent.new()
	world.setup_run(LAYOUT, rules, 3, source, typing_run)
	world.begin_sector(stage, rules, SeededRng.new(seed), 0)
	return world


func _steps(world: GameWorld, count: int) -> void:
	for i in count:
		world.step(GameWorld.DT)


func _step_until(world: GameWorld, predicate: Callable, max_ticks: int) -> bool:
	for i in max_ticks:
		if bool(predicate.call()):
			return true
		world.step(GameWorld.DT)
	return bool(predicate.call())


func _core_hitbox(boss: Entity) -> Hitbox:
	return boss.get_node_or_null(^"CoreHitbox") as Hitbox


func _force_phase(world: GameWorld, boss: Entity, phase_index: int) -> bool:
	var health := boss.health()
	var target_fraction := 0.60 if phase_index == 1 else 0.20
	var amount := health.hp - health.max_hp * target_fraction
	if amount > 0.0:
		world._on_damage(_core_hitbox(boss), amount, boss.global_position)
	var brain := boss.get_component(BossBrain) as BossBrain
	return _step_until(world, func() -> bool: return brain.phase_index == phase_index, 60)


func test_stage_1_grace_is_sixty_seconds_in_data() -> void:
	assert_almost_eq(STAGE_1.typing_grace_time, 60.0, 0.0001,
		"stage_1 opens with a 60s typing grace")
	assert_true(STAGE_1_TIME.at_time >= STAGE_1.typing_grace_time,
		"the level 1 TIME segment waits for the grace")


func test_no_time_segment_before_grace() -> void:
	var segment := _time_segment(&"grace_time_test", 2.0, 4.0)
	var world := _make_world(_stage(10.0, [segment] as Array[TypingSegmentDef]))
	var ever_active := false
	for i in 594:
		world.step(GameWorld.DT)
		ever_active = ever_active or world.typing.is_active()
	assert_false(ever_active, "no TIME segment starts inside the grace")
	assert_false(world.typing.is_active(), "the segment is still pending at the grace edge")
	assert_true(_step_until(world, func() -> bool: return world.typing.is_active(), 120),
		"the pending TIME segment begins after the grace")
	assert_eq(world.typing.segment_id(), &"grace_time_test", "the pending segment starts normally")


func test_mid_boss_does_not_type_before_grace() -> void:
	var world := _make_world(STAGE_1, Autopilot.new(), false, 7)
	assert_true(_step_until(world, func() -> bool: return world.mid_boss != null, 60 * 35),
		"the stage 1 mid boss spawns")
	var boss := world.mid_boss
	assert_not_null(boss, "the mid boss exists")
	if boss == null:
		return
	var brain := boss.get_component(BossBrain) as BossBrain
	assert_not_null(brain, "the mid boss has a brain")
	if brain == null:
		return
	assert_true(_step_until(world, func() -> bool: return not brain.is_entering(), 240),
		"the mid boss finishes its entrance")
	assert_true(_force_phase(world, boss, 1), "the mid boss reaches its typing phase")
	assert_lt(world.typing._stage_clock, 60.0, "the phase is reached inside the grace")
	var ever_active := world.typing.is_active()
	var ever_held := brain.typing_hold
	for i in 120:
		world.step(GameWorld.DT)
		ever_active = ever_active or world.typing.is_active()
		if is_instance_valid(brain):
			ever_held = ever_held or brain.typing_hold
	assert_lt(world.typing._stage_clock, 60.0, "the observation window stays inside the grace")
	assert_false(ever_active, "typing never becomes active before the grace")
	assert_false(ever_held, "the mid boss is never put into a typing hold before the grace")
	assert_gt(world.typing._boss_triggered.size(), 0, "the boss phase is consumed as a skip")


func test_boss_phase_after_grace_still_types() -> void:
	var segment := MID_SEGMENT.duplicate(true) as TypingSegmentDef
	var world := _make_world(_stage(5.0, [segment] as Array[TypingSegmentDef]))
	_steps(world, 360)
	assert_gte(world.typing._stage_clock, 5.0, "the stage clock has passed the grace")
	world._spawn_mid_boss(GATEKEEPER)
	_steps(world, 90)
	var boss := world.mid_boss
	assert_not_null(boss, "the gatekeeper is in play")
	if boss == null:
		return
	var brain := boss.get_component(BossBrain) as BossBrain
	assert_not_null(brain, "the gatekeeper has a brain")
	if brain == null:
		return
	assert_true(_force_phase(world, boss, 1), "the boss reaches the typing phase")
	assert_true(_step_until(world, func() -> bool: return world.typing.is_active(), 120),
		"the boss typing phase starts after the grace")
	assert_eq(world.typing.segment_id(), segment.id, "the authored boss segment runs")
	assert_true(brain.typing_hold, "the boss is held once typing starts")


func test_grace_zero_keeps_old_behaviour() -> void:
	var segment := _time_segment(&"grace_zero_test", 2.0, 6.0)
	var world := _make_world(_stage(0.0, [segment] as Array[TypingSegmentDef]))
	_steps(world, 130)
	assert_true(world.typing.is_active(), "a zero grace starts TIME segments on their time")
	assert_eq(world.typing.segment_id(), &"grace_zero_test", "the authored segment runs")


func test_type_pew_run_ignores_grace() -> void:
	var template := _time_segment(&"grace_type_template", 5.0, 6.0)
	var world := _make_world(_stage(60.0, [template] as Array[TypingSegmentDef]), null, true)
	_steps(world, 3)
	assert_true(world.typing.typing_run_enabled(), "the run is a Type Pew run")
	assert_true(world.typing.is_active(), "Type Pew starts its wave segment immediately")
	assert_eq(world.typing.segment_id(), TYPE_RUN_SEGMENT, "Type Pew uses its runtime wave segment")
