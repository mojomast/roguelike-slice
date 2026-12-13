extends GutTest
## TYP-14B contract: boss typing phases trigger from real boss phase changes,
## hold the boss, turn typed words into damage, punish timeouts and release
## cleanly either by clearing the phase or by hitting the duration cap.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const GATEKEEPER: BossDef = preload("res://data/bosses/gatekeeper.tres")
const MID_SEGMENT: TypingSegmentDef = preload("res://data/typing/segments/l1_mid_boss.tres")
const END_SEGMENT: TypingSegmentDef = preload("res://data/typing/segments/l1_end_boss.tres")
const TMP_PATH := "user://test_typing_boss_runtime_settings.cfg"
const CENTRE := Vector2(640, 360)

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


func _boss_segment(
	source: TypingSegmentDef,
	duration := -1.0,
	words_per_phase := -1,
	mechanic := -1,
	phrase_time := -1.0
) -> TypingSegmentDef:
	var segment := source.duplicate(true) as TypingSegmentDef
	if segment.phase != null:
		segment.phase = segment.phase.duplicate(true) as TypingPhaseDef
	if duration > 0.0:
		segment.duration = duration
	if words_per_phase > 0:
		segment.phase.words_per_phase = words_per_phase
	if mechanic >= 0:
		segment.phase.mechanic = mechanic
	if phrase_time > 0.0:
		segment.phase.phrase_time = phrase_time
	return segment


func _stage_with_segments(segments: Array[TypingSegmentDef]) -> StageDef:
	var stage := StageDef.new()
	stage.id = &"typing_boss_runtime_test"
	stage.display_name = "Typing Boss Runtime Test"
	stage.duration = 30.0
	stage.scroll_speed = 0.0
	stage.typing_segments = segments
	return stage


func _make_world(stage: StageDef, seed := 1234) -> GameWorld:
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, QuietIntent.new())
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


func _spawn_gatekeeper(world: GameWorld, as_mid_boss := false) -> Entity:
	if as_mid_boss:
		world._spawn_mid_boss(GATEKEEPER)
	else:
		world._spawn_boss(GATEKEEPER)
	_steps(world, 90)
	return world.mid_boss if as_mid_boss else world.boss


func _core_hitbox(boss: Entity) -> Hitbox:
	return boss.get_node_or_null(^"CoreHitbox") as Hitbox


func _force_phase(world: GameWorld, boss: Entity, phase_index: int) -> void:
	var health := boss.health()
	var target_fraction := 0.60 if phase_index == 1 else 0.20
	var amount := health.hp - health.max_hp * target_fraction
	if amount > 0.0:
		world._on_damage(_core_hitbox(boss), amount, boss.global_position)
	var brain := boss.get_component(BossBrain) as BossBrain
	assert_true(
		_step_until(world, func() -> bool: return brain.phase_index == phase_index, 30),
		"the boss enters phase %d" % phase_index
	)


func _start_boss_segment(world: GameWorld, boss: Entity, phase_index: int, id: StringName) -> void:
	_force_phase(world, boss, phase_index)
	assert_true(
		_step_until(world, func() -> bool: return world.typing.segment_id() == id, 120),
		"the boss typing segment starts"
	)


func _wait_for_carriers(world: GameWorld) -> void:
	assert_true(
		_step_until(world, func() -> bool: return not world.typing.carriers.is_empty(), 240),
		"boss word carriers spawn"
	)


func _finish_target(world: GameWorld, target_id: int) -> void:
	var engine := world.typing.engine()
	var remaining := engine.remaining(target_id)
	for i in remaining.length():
		engine.feed(remaining.substr(i, 1))


func _finish_first_target(world: GameWorld) -> int:
	var engine := world.typing.engine()
	assert_false(engine.targets().is_empty(), "a boss word is available")
	var target_id := int(engine.targets()[0])
	_finish_target(world, target_id)
	return target_id



func _first_boss_part(boss: Entity) -> BossPart:
	for child in boss.get_children():
		var part := child as BossPart
		if part != null and not part.dead:
			return part
	return null

func _carrier_for(world: GameWorld, target_id: int) -> TypingCarrier:
	for carrier in world.typing.carriers:
		if carrier.target_id == target_id:
			return carrier
	return null


func test_boss_segment_starts_when_the_boss_enters_the_phase() -> void:
	var segment := _boss_segment(MID_SEGMENT)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	assert_true(world.typing.is_active(), "the director is running the boss segment")
	var brain := boss.get_component(BossBrain) as BossBrain
	assert_true(brain.typing_hold, "the boss is held as soon as the segment opens")


func test_boss_is_held_and_cannot_be_damaged_by_the_ship_while_typing() -> void:
	var segment := _boss_segment(MID_SEGMENT)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var brain := boss.get_component(BossBrain) as BossBrain
	var hp_before := boss.health().hp
	var pos_before := boss.global_position
	var shots_before := world.bullets.spawned_total
	_steps(world, 45)
	assert_eq(boss.global_position, pos_before, "the held boss does not move")
	assert_eq(world.bullets.spawned_total, shots_before, "the held boss fires no patterns")
	world._on_damage(_core_hitbox(boss), 10.0, boss.global_position)
	assert_almost_eq(boss.health().hp, hp_before, 0.0001, "non-typing damage is ignored")
	var part := _first_boss_part(boss)
	assert_not_null(part, "the gatekeeper fixture has a destructible part")
	if part != null:
		var part_hp_before := part.health().hp
		world._on_damage(part.hitbox, 4.0, part.global_position)
		assert_almost_eq(part.health().hp, part_hp_before, 0.0001,
			"non-typing damage cannot hurt a boss part either")
	assert_true(brain.typing_hold, "the hold is still active")


func test_typed_word_damages_the_boss_by_damage_per_word() -> void:
	var segment := _boss_segment(MID_SEGMENT)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var hp_before := boss.health().hp
	_finish_first_target(world)
	var expected := segment.phase.damage_per_word * boss.health().max_hp
	assert_almost_eq(hp_before - boss.health().hp, expected, 0.001,
		"one damage word removes damage_per_word of max hp")


func test_sequential_mechanic_only_unlocks_the_next_word() -> void:
	var segment := _boss_segment(MID_SEGMENT)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var engine := world.typing.engine()
	var ids := engine.targets()
	assert_eq(ids.size(), 4, "every word of the opening phrase is shown")
	var locked_count := 0
	for carrier in world.typing.carriers:
		if carrier.locked:
			locked_count += 1
	assert_eq(locked_count, 3, "all but the next sequential word are dimmed and locked")
	var second := int(ids[1])
	var second_word := engine.text(second)
	engine.feed(second_word.substr(0, 1))
	assert_eq(engine.progress(second), 0, "input cannot lock the second word early")
	_finish_target(world, int(ids[0]))
	var second_carrier := _carrier_for(world, second)
	assert_not_null(second_carrier, "the second word remains on screen")
	assert_false(second_carrier.locked, "completing the first word unlocks the next one")


func test_simultaneous_mechanic_spawns_all_words_at_once() -> void:
	var segment := _boss_segment(END_SEGMENT)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world)
	_start_boss_segment(world, boss, 2, segment.id)
	_wait_for_carriers(world)
	var words := TypingMechanicRules.phrase_words(segment.phase.phrases[0])
	assert_eq(world.typing.carriers.size(), words.size(), "all simultaneous phrase words spawn together")
	for carrier in world.typing.carriers:
		assert_null(carrier.enemy, "boss words are bodiless diamond carriers")
		assert_false(carrier.locked, "simultaneous words are all unlocked")
		assert_lt(carrier.global_position.y, CENTRE.y, "the carrier is in the arc above the ship")


func test_phrase_timeout_fires_the_fail_pattern_and_restarts() -> void:
	var segment := _boss_segment(MID_SEGMENT, 5.0, -1, -1, 0.4)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var shots_before := world.bullets.spawned_total
	var brain := boss.get_component(BossBrain) as BossBrain
	var volleys_before := brain.emitters()[0].shots_fired
	_steps(world, 75)
	assert_gt(world.bullets.spawned_total, shots_before, "the timeout fires the fail pattern")
	assert_eq(brain.emitters()[0].shots_fired - volleys_before, 2,
		"both fail-pattern bursts fire even though the gun is held")
	assert_true(world.typing.is_active(), "the segment continues after the fail")
	assert_false(world.typing.carriers.is_empty(), "the phrase words respawn")


func test_clot_burst_spawns_bonus_words() -> void:
	var segment := _boss_segment(MID_SEGMENT, -1.0, -1, TypingPhaseDef.Mechanic.CLOT_BURST)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var phrase_count := TypingMechanicRules.phrase_words(segment.phase.phrases[0]).size()
	assert_eq(world.typing.carriers.size(), phrase_count + 2, "two bonus carriers join the phrase")
	var bonus_count := 0
	for carrier in world.typing.carriers:
		if StringName(world.typing._boss_target_kind.get(carrier.target_id, &"")) == &"bonus":
			bonus_count += 1
			assert_gte(carrier.word.length(), 3, "bonus words have at least three letters")
			assert_lte(carrier.word.length(), 4, "bonus words have at most four letters")
	assert_eq(bonus_count, 2, "exactly two spawned carriers are bonus words")


func test_finishing_the_phase_advances_the_boss() -> void:
	var segment := _boss_segment(MID_SEGMENT, -1.0, 1)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var brain := boss.get_component(BossBrain) as BossBrain
	_finish_first_target(world)
	assert_true(
		_step_until(world, func() -> bool: return brain.phase_index == 2, 60),
		"clearing the typing phase moves the boss to the next hp phase"
	)
	assert_false(world.typing.is_active(), "the cleared segment ends")


func test_duration_cap_releases_the_boss_without_clearing() -> void:
	var segment := _boss_segment(MID_SEGMENT, 0.5, 99)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_start_boss_segment(world, boss, 1, segment.id)
	_wait_for_carriers(world)
	var brain := boss.get_component(BossBrain) as BossBrain
	_steps(world, 40)
	assert_false(world.typing.is_active(), "the duration cap ends the segment")
	assert_false(brain.typing_hold, "the cap releases the boss")
	assert_eq(brain.phase_index, 1, "the boss remains in the uncleared phase")
	assert_gt(boss.health().fraction(), 0.25, "the cap does not force the next hp threshold")


func test_setting_off_skips_boss_segments() -> void:
	_settings.typing_segments_enabled = false
	var segment := _boss_segment(MID_SEGMENT)
	var world := _make_world(_stage_with_segments([segment] as Array[TypingSegmentDef]))
	var boss := _spawn_gatekeeper(world, true)
	_force_phase(world, boss, 1)
	_steps(world, 120)
	assert_false(world.typing.is_active(), "boss segments do not start while disabled")
	var brain := boss.get_component(BossBrain) as BossBrain
	assert_false(brain.typing_hold, "the boss is never held")


func test_mid_boss_and_end_boss_segments_trigger_independently() -> void:
	var mid := _boss_segment(MID_SEGMENT, -1.0, 1)
	var end := _boss_segment(END_SEGMENT)
	var world := _make_world(_stage_with_segments([mid, end] as Array[TypingSegmentDef]))
	world._spawn_mid_boss(GATEKEEPER)
	world._spawn_boss(GATEKEEPER)
	_steps(world, 90)
	var mid_boss := world.mid_boss
	var end_boss := world.boss
	_start_boss_segment(world, mid_boss, 1, mid.id)
	_wait_for_carriers(world)
	_finish_first_target(world)
	assert_true(
		_step_until(world, func() -> bool: return not world.typing.is_active(), 90),
		"the mid-boss segment ends"
	)
	assert_ne(world.typing.segment_id(), end.id, "the mid-boss phase does not consume the end-boss trigger")
	_force_phase(world, end_boss, 2)
	assert_true(
		_step_until(world, func() -> bool: return world.typing.segment_id() == end.id, 180),
		"the end-boss segment still starts when its own boss enters phase two"
	)
	assert_eq(world.typing.segment_id(), end.id, "the two boss triggers run as independent segments")

