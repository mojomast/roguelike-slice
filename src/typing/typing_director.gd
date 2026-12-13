class_name TypingDirector
extends Node
## Runs TIME-triggered typing segments inside a GameWorld: pauses the wave
## director, clears the field, docks the ship, turns keystrokes into engine
## input, and flies word carriers at the ship until the segment times out.

enum State { IDLE, GRACE, DOCKING, RUNNING }

const CENTRE := Vector2(640, 360)
const GRACE_SECONDS := 1.5
const DOCK_SECONDS := 0.6
const RING_RADIUS := 700.0
const BASE_APPROACH_SPEED := 70.0
const HIT_RADIUS := 36.0
const BASE_SPAWN_INTERVAL := 0.9
const START_BANNER := "TYPE TO SURVIVE"
const MEDIUM_OR_EASIER_MISTAKE_RATE := 0.02
const HARD_MISTAKE_RATE := 0.06
## The headless autopilot is a competent typist: it types this much faster than
## the difficulty's target wpm so seeded runs stay winnable.
const BOT_SKILL := 1.8


class NeutralIntent extends RefCounted:
	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


## Live carriers. Public for UI and tests; mutate them through the director.
var carriers: Array[TypingCarrier] = []
var input: TypingInput
## Ability words and mult rewards are recorded until their executor ticket.
var recorded_abilities: Array[StringName] = []
var recorded_mult_boosts: Array[int] = []

var _world: GameWorld
var _engine: TypingEngine
var _rewards := TypingRewards.new()
var _neutral_intent := NeutralIntent.new()
var _state := State.IDLE
var _stage: StageDef
var _sector_index := -1
var _stage_clock := 0.0
var _time_segments: Array[TypingSegmentDef] = []
var _next_segment := 0
var _segment: TypingSegmentDef
var _profile: TypingDifficultyDef
var _rng: SeededRng
var _bot: TypingAutopilot
var _saved_intent: Variant
var _saved_position := Vector2.ZERO
var _dock_from := Vector2.ZERO
var _grace_left := 0.0
var _dock_elapsed := 0.0
var _elapsed := 0.0
var _spawn_timer := 0.0
var _tier := 0
var _words := 0
var _best_combo := 0


func setup(p_world: GameWorld) -> void:
	_world = p_world
	if input == null:
		input = TypingInput.new()
		input.name = "TypingInput"
		add_child(input)
	input.active = false
	_clear_carriers()
	_engine = null
	_bot = null
	_saved_intent = null
	_state = State.IDLE
	_stage = null
	_sector_index = -1
	_segment = null


func is_active() -> bool:
	return _state != State.IDLE


func segment_id() -> StringName:
	return _segment.id if _segment != null and is_active() else &""


func engine() -> TypingEngine:
	return _engine


func stats() -> Dictionary:
	return {
		"words": _words,
		"letters": _engine.letters_typed if _engine != null else 0,
		"mistakes": _engine.mistakes_total if _engine != null else 0,
		"best_combo": _best_combo,
		"score": _engine.score() if _engine != null else 0,
	}


## Advances typing mode. True means the segment owns this tick and GameWorld
## must leave its wave director frozen; every other system still ticks.
func tick(dt: float) -> bool:
	if _world == null or _world.controller == null:
		return false
	_configure_stage_if_needed()
	var was_active := is_active()
	match _state:
		State.IDLE:
			_stage_clock += dt
			var due := _take_due_segment()
			if due != null and not _world.finished:
				_begin_segment(due)
		State.GRACE:
			_grace_left -= dt
			if _grace_left <= 0.0:
				_remove_normal_enemies()
				_world.controller.intent_source = _neutral_intent
				var leftover := _world.bullets.cancel_all(BulletField.Team.ENEMY)
				if not leftover.is_empty():
					EventBus.bullets_cancelled.emit(CENTRE, leftover.size())
				_state = State.DOCKING
				_dock_elapsed = 0.0
				_dock_from = _world.player.position
		State.DOCKING:
			_dock_elapsed += dt
			var t := clampf(_dock_elapsed / DOCK_SECONDS, 0.0, 1.0)
			_world.player.position = _dock_from.lerp(CENTRE, t)
			if t >= 1.0:
				_world.player.position = CENTRE
				_state = State.RUNNING
				_elapsed = 0.0
				_spawn_timer = 0.0
		State.RUNNING:
			_run_tick(dt)
	return was_active or is_active()


func _configure_stage_if_needed() -> void:
	if _world.stage == _stage and _world.sector_index == _sector_index:
		return
	_stage = _world.stage
	_sector_index = _world.sector_index
	_stage_clock = 0.0
	_next_segment = 0
	_time_segments.clear()
	if _stage != null:
		for segment in _stage.typing_segments:
			if segment != null and segment.trigger == TypingSegmentDef.Trigger.TIME:
				_time_segments.append(segment)
		_time_segments.sort_custom(func(a: TypingSegmentDef, b: TypingSegmentDef) -> bool:
			return a.at_time < b.at_time)
	_rng = _world.ctx.rng.child("typing") if _world.ctx.rng != null else SeededRng.new(1)


## Takes the next due TIME segment in at_time order. Disabled segments are
## consumed here too, so they stay skipped if the setting is later re-enabled.
func _take_due_segment() -> TypingSegmentDef:
	while _next_segment < _time_segments.size():
		var segment := _time_segments[_next_segment]
		if segment.at_time > _stage_clock:
			return null
		_next_segment += 1
		if Settings.instance().typing_segments_enabled:
			return segment
	return null


func _begin_segment(segment: TypingSegmentDef) -> void:
	_segment = segment
	_state = State.GRACE
	_grace_left = GRACE_SECONDS
	_profile = TypingSettings.profile()
	if _profile == null:
		_profile = TypingDifficultyDef.new()
	_engine = TypingEngine.new()
	_engine.setup(_profile)
	_connect_engine()
	_rewards.reset()
	recorded_abilities.clear()
	recorded_mult_boosts.clear()
	_tier = 0
	_words = 0
	_best_combo = 0
	_saved_position = _world.player.position
	# The pilot keeps flying through the grace period (so the ship can dodge
	# what the doomed enemies still fire); the ship is neutralised at docking.
	_saved_intent = _world.controller.intent_source
	input.active = true
	input.drain()
	_make_autopilot()
	var cancelled := _world.bullets.cancel_all(BulletField.Team.ENEMY)
	if not cancelled.is_empty():
		EventBus.bullets_cancelled.emit(CENTRE, cancelled.size())
	EventBus.typing_segment_started.emit(segment.id)
	EventBus.typing_banner.emit(START_BANNER)


func _make_autopilot() -> void:
	_bot = null
	if not (_saved_intent is Autopilot):
		return
	var mistake_rate := HARD_MISTAKE_RATE if _profile.id == &"hard" else MEDIUM_OR_EASIER_MISTAKE_RATE
	var wpm := _profile.target_wpm * BOT_SKILL * Settings.instance().typing_speed_scale
	_bot = TypingAutopilot.new()
	_bot.setup(_rng.child("autopilot"), wpm, mistake_rate)


func _connect_engine() -> void:
	_engine.letter_accepted.connect(func(id: int, index: int, ch: String) -> void:
		EventBus.typing_letter.emit(id, index, ch))
	_engine.mistake.connect(func(id: int, expected: String, got: String) -> void:
		EventBus.typing_mistake.emit(id, expected, got))
	_engine.phrase_completed.connect(func(phrase_id: int, text: String) -> void:
		EventBus.typing_phrase_completed.emit(phrase_id, text))
	_engine.word_completed.connect(_on_word_completed)
	_engine.combo_changed.connect(_on_combo_changed)


func _remove_normal_enemies() -> void:
	for e: Entity in _world.ctx.enemies.duplicate():
		if e == _world.boss or e == _world.mid_boss:
			continue
		_world.ctx.enemies.erase(e)
		e.despawn()


func _run_tick(dt: float) -> void:
	_elapsed += dt
	_drain_input()
	_type_with_autopilot(dt)
	_advance_carriers(dt)
	_spawn_carriers(dt)
	if _elapsed >= _segment.duration:
		_finish_segment()


func _drain_input() -> void:
	for token in input.drain():
		_feed_token(token)


func _feed_token(token: String) -> void:
	if token == TypingInput.BACKSPACE_TOKEN:
		_engine.backspace()
	elif token == " " and not _profile.require_punctuation:
		return
	else:
		_engine.feed(token)


func _type_with_autopilot(dt: float) -> void:
	if _bot == null or _engine == null:
		return
	var id := _engine.locked()
	if id == 0:
		id = _most_urgent_target()
	if id == 0:
		return
	for token in _bot.chars_for_tick(_engine.remaining(id), dt):
		_feed_token(token)


func _most_urgent_target() -> int:
	var best := 0
	var best_distance := INF
	var ship := _world.player.global_position
	for carrier: TypingCarrier in carriers:
		var distance: float = carrier.distance_to(ship)
		if distance < best_distance:
			best_distance = distance
			best = carrier.target_id
	return best


func _advance_carriers(dt: float) -> void:
	var ship := _world.player.global_position
	for carrier_any: Variant in carriers.duplicate():
		var carrier := carrier_any as TypingCarrier
		carrier.advance(dt)
		var distance: float = carrier.distance_to(ship)
		var urgency := 1.0 - clampf(distance / RING_RADIUS, 0.0, 1.0)
		_engine.set_urgency(carrier.target_id, urgency)
		carrier.set_progress(_engine.progress(carrier.target_id))
		if distance <= HIT_RADIUS:
			var at: Vector2 = carrier.global_position
			_engine.remove_target(carrier.target_id)
			_remove_carrier(carrier)
			_world._player_hit(at)


func _spawn_carriers(dt: float) -> void:
	if carriers.size() >= _segment.max_live_words:
		return
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	var pacing := maxf(_segment.glyph_shot_rate * _profile.glyph_shot_rate_mult, 0.01)
	_spawn_timer = BASE_SPAWN_INTERVAL / pacing
	_spawn_carrier()


func _spawn_carrier() -> bool:
	if _segment.word_bank == null or _segment.roster.is_empty():
		return false
	var enemy := _rng.pick(_segment.roster) as EnemyDef
	if enemy == null:
		return false
	var word := _segment.word_bank.pick(
		_rng, _profile.min_word_len, _profile.max_word_len, _engine.first_letters_in_use())
	if word.is_empty():
		return false
	var target_id := _engine.add_target(word, 0.0)
	if target_id < 0:
		return false
	var angle := _rng.randf() * TAU
	var spawn := CENTRE + Vector2.RIGHT.rotated(angle) * RING_RADIUS
	var speed := BASE_APPROACH_SPEED * _profile.approach_speed_mult * Settings.instance().typing_speed_scale
	var carrier := TypingCarrier.new()
	carrier.setup(target_id, enemy, word, spawn, CENTRE, speed)
	add_child(carrier)
	carriers.append(carrier)
	return true


func _on_word_completed(target_id: int, word: String, chips: int) -> void:
	var carrier := _carrier_for(target_id)
	var at := CENTRE
	var enemy: EnemyDef = null
	if carrier != null:
		at = carrier.global_position
		enemy = carrier.enemy
		_remove_carrier(carrier)
	if VFX.has_def(&"explode_small"):
		VFX.play(&"explode_small", at)
	if enemy != null:
		var pts := _world.score.add_kill(enemy.points, _world.ctx.rules)
		EventBus.enemy_destroyed.emit(enemy.id, at, pts)
		_world.stats.kills += 1
	_words += 1
	EventBus.typing_word_completed.emit(target_id, word, chips, at)


func _carrier_for(target_id: int) -> TypingCarrier:
	for carrier in carriers:
		if carrier.target_id == target_id:
			return carrier
	return null


func _remove_carrier(carrier: TypingCarrier) -> void:
	carriers.erase(carrier)
	carrier.queue_free()


func _clear_carriers() -> void:
	for carrier in carriers.duplicate():
		carrier.queue_free()
	carriers.clear()


func _on_combo_changed(combo: int, tier: int) -> void:
	_best_combo = maxi(_best_combo, combo)
	EventBus.typing_combo_changed.emit(combo, tier)
	var grants := _rewards.on_tier_changed(_tier, tier)
	_tier = tier
	for def in grants:
		EventBus.typing_banner.emit(def.banner)
		for reward in def.rewards:
			_record_or_apply_reward(reward)


func _record_or_apply_reward(reward: Dictionary) -> void:
	var kind := int(reward.get("kind", -1))
	match kind:
		TypingRewardDef.Kind.SHIELD:
			var amount := int(reward.get("amount", 0))
			var maximum := _world.ctx.rules.i("shield_hits")
			_world.controller.shield_hp = mini(_world.controller.shield_hp + amount, maximum)
			if _world.controller.shield_hp > 0:
				_world.controller.shield.visible = true
		TypingRewardDef.Kind.ABILITY:
			recorded_abilities.append(StringName(reward.get("ability", &"")))
		TypingRewardDef.Kind.MULT_BOOST:
			recorded_mult_boosts.append(int(reward.get("amount", 0)))


func _finish_segment() -> void:
	var finished_segment := _segment
	var final_stats := stats()
	var cashout := _engine.score() if _engine != null else 0
	_world.score.add_overflow(cashout, _world.ctx.rules)
	_clear_carriers()
	input.active = false
	input.drain()
	_world.player.position = _saved_position
	_world.ctx.player_pos = _saved_position
	if _saved_intent != null:
		_world.controller.intent_source = _saved_intent
	_state = State.IDLE
	EventBus.typing_segment_ended.emit(finished_segment.id, final_stats)
	_segment = null
