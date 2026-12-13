class_name TypingDirector
extends Node
## Runs TIME-triggered typing segments inside a GameWorld: pauses the wave
## director, clears the field, docks the ship, turns keystrokes into engine
## input, flies word carriers at the ship, draws the typing UI and executes
## the segment's glyph-shot and combo-reward rules.

enum State { IDLE, GRACE, DOCKING, RUNNING }

const CENTRE := Vector2(640, 360)
const GRACE_SECONDS := 1.5
const DOCK_SECONDS := 0.6
const RING_RADIUS := 700.0
## Carriers appear just outside the pushed-in iris view (half view 512 x 288).
const SPAWN_RADIUS_X := 700.0
const SPAWN_RADIUS_Y := 420.0
## Reference travel distance: carriers spawned closer to the centre (top and bottom
## edges) are slowed in proportion so every carrier takes the same time to arrive.
const SPAWN_REFERENCE_DISTANCE := 700.0
const BASE_APPROACH_SPEED := 70.0
const HIT_RADIUS := 36.0
const BASE_SPAWN_INTERVAL := 0.9
const START_BANNER := "TYPE TO SURVIVE"
const MEDIUM_OR_EASIER_MISTAKE_RATE := 0.02
const HARD_MISTAKE_RATE := 0.06
## The headless autopilot is a competent typist: it types this much faster than
## the difficulty's target wpm so seeded runs stay winnable.
const BOT_SKILL := 1.8
const BOT_MIN_WPM := 44.0
## Above the Lock-On Iris overlay (layer 20) so the ticker and tags are never dimmed.
const UI_LAYER := 25
const GLYPH_SHOT_SPEED := 150.0
const GLYPH_SHOTS_PER_SECOND := 0.35
const RETURNED_SHOT_POINTS := 10
const SLOW_DURATION := 6.0
const SLOW_SPEED_SCALE := 0.5
const SURGE_WORD_COUNT := 5
## A newly emptied shield covers the rest of a close typing-impact cluster.
const SHIELD_OVERLAP_GRACE := 15.0 / 60.0
const ABILITIES_BANK: WordBankDef = preload("res://data/typing/words/abilities.tres")
const SUPPORTED_ABILITIES: Array[StringName] = [&"mend", &"purge", &"slow", &"lance", &"surge"]


class NeutralIntent extends RefCounted:
	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


class GlyphShotView extends Node2D:
	## Tiny renderer for the pure GlyphShotField. Positions are already world
	## coordinates; reflected shots are tinted gold.
	const GLYPH_KEY := "glyph_shot"
	const GLYPH_TEXTURE_PATH := "res://assets/ui/typing/glyph_shot.png"
	const SHOT_RADIUS := 12.0
	const LETTER_SIZE := 13
	const NORMAL_COLOUR := Color(0.35, 0.9, 1.0)
	const REFLECTED_COLOUR := Color(1.0, 0.78, 0.22)

	var shots: Array = []
	var _texture: Texture2D
	var _texture_checked := false


	func set_shots(value: Array) -> void:
		shots = value
		queue_redraw()


	func _glyph_texture() -> Texture2D:
		if _texture_checked:
			return _texture
		_texture_checked = true
		var entry := SkinLibrary.lookup(GLYPH_KEY)
		var art: Variant = entry.get("texture", null)
		if art is Texture2D:
			_texture = art as Texture2D
		if _texture == null and ResourceLoader.exists(GLYPH_TEXTURE_PATH):
			var loaded: Resource = load(GLYPH_TEXTURE_PATH)
			if loaded is Texture2D:
				_texture = loaded as Texture2D
		return _texture


	func _draw() -> void:
		if shots.is_empty():
			return
		var font := ThemeDB.fallback_font
		var texture := _glyph_texture()
		for item in shots:
			var shot: Dictionary = item
			var pos: Vector2 = shot["pos"]
			var letter := String(shot["letter"])
			var colour := REFLECTED_COLOUR if bool(shot["reflected"]) else NORMAL_COLOUR
			if texture != null:
				var size := texture.get_size()
				var scale := SHOT_RADIUS * 2.4 / maxf(size.x, size.y)
				draw_set_transform(pos, 0.0, Vector2.ONE * scale)
				draw_texture(texture, -size * 0.5, colour)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_circle(pos, SHOT_RADIUS, Color(colour, 0.28))
				draw_arc(pos, SHOT_RADIUS, 0.0, TAU, 20, colour, 2.0)
			var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_SIZE).x
			draw_string(font, pos + Vector2(-width * 0.5, float(LETTER_SIZE) * 0.36), letter,
				HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_SIZE, Color.WHITE)


## Live carriers. Public for UI and tests; mutate them through the director.
var carriers: Array[TypingCarrier] = []
var input: TypingInput
## Ability and mult rewards remain visible to tests and debugging even though
## they are now executed as well as recorded.
var recorded_abilities: Array[StringName] = []
var recorded_mult_boosts: Array[int] = []
var ui_layer: CanvasLayer
var ticker: TypingTicker
var tags: TypingWordTags
var view: TypingView
var glyph_shots: GlyphShotField
## Fraction added by MULT_BOOST rewards (25 percent is 0.25).
var mult_bonus := 0.0
## Number of upcoming completed words whose chips are doubled by surge.
var surge_words_left := 0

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
var _glyph_rng: SeededRng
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
var _shot_timers: Dictionary = {}
var _shot_view: GlyphShotView
var _ability_queue: Array[StringName] = []
var _armed_abilities: Dictionary = {}
var _slow_left := 0.0


func setup(p_world: GameWorld) -> void:
	_world = p_world
	if input == null:
		input = TypingInput.new()
		input.name = "TypingInput"
		add_child(input)
	input.active = false
	_build_ui()
	_make_glyph_field()
	_clear_carriers()
	_engine = null
	_bot = null
	_saved_intent = null
	_state = State.IDLE
	_stage = null
	_sector_index = -1
	_segment = null
	_profile = null
	_tier = 0
	_words = 0
	_best_combo = 0
	mult_bonus = 0.0
	surge_words_left = 0
	_slow_left = 0.0
	_shot_timers.clear()
	_ability_queue.clear()
	_armed_abilities.clear()
	_sync_ui_state()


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
				if view != null:
					view.enter()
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
	if view != null:
		view.tick(dt)
	_sync_ui_state()
	return was_active or is_active()


func _build_ui() -> void:
	if ui_layer == null or not is_instance_valid(ui_layer):
		ui_layer = CanvasLayer.new()
		ui_layer.name = "TypingUILayer"
		ui_layer.layer = UI_LAYER
		add_child(ui_layer)
		ticker = TypingTicker.new()
		ticker.name = "TypingTicker"
		ui_layer.add_child(ticker)
		tags = TypingWordTags.new()
		tags.name = "TypingWordTags"
		ui_layer.add_child(tags)
	if view == null or not is_instance_valid(view):
		view = TypingView.new()
		view.name = "TypingView"
		add_child(view)
	if _shot_view == null or not is_instance_valid(_shot_view):
		_shot_view = GlyphShotView.new()
		_shot_view.name = "GlyphShots"
		add_child(_shot_view)
	_apply_accessibility()
	ui_layer.visible = false
	ticker.visible = false
	tags.visible = false
	_shot_view.visible = false
	view.setup(_world.camera_rig(), self)


func _apply_accessibility() -> void:
	var settings := Settings.instance()
	var reduced := Settings.reduced_motion()
	if ticker != null:
		ticker.text_scale = settings.typing_text_scale
		ticker.reduced_motion = reduced
	if view != null:
		view.reduced_motion = reduced


func _make_glyph_field() -> void:
	glyph_shots = GlyphShotField.new()
	glyph_shots.case_sensitive = _profile != null and _profile.case_sensitive
	glyph_shots.arrived.connect(_on_glyph_shot_arrived)
	glyph_shots.returned.connect(_on_glyph_shot_returned)
	if _shot_view != null:
		_shot_view.set_shots([])


func _sync_ui_state() -> void:
	var active := is_active()
	if ui_layer != null:
		ui_layer.visible = active
	if ticker != null:
		ticker.visible = active
	if tags != null:
		tags.visible = active
	if _shot_view != null:
		_shot_view.visible = active and glyph_shots != null and glyph_shots.count() > 0
	if not active:
		return
	_apply_accessibility()
	_update_word_tags()
	_update_ticker_queue()


func _update_word_tags() -> void:
	if tags == null or _engine == null:
		return
	for carrier in carriers:
		tags.set_tag(carrier.target_id, carrier.word, _engine.progress(carrier.target_id), carrier.global_position)
	tags.set_locked(_engine.locked())


func _update_ticker_queue() -> void:
	if ticker == null or _engine == null:
		return
	var words := PackedStringArray()
	var locked := _engine.locked()
	for id in _engine.targets():
		if id != locked:
			words.append(_engine.text(id))
	ticker.set_queue(words)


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
	mult_bonus = 0.0
	surge_words_left = 0
	_slow_left = 0.0
	_tier = 0
	_words = 0
	_best_combo = 0
	_shot_timers.clear()
	_ability_queue.clear()
	_armed_abilities.clear()
	_glyph_rng = _rng.child("glyph_shots")
	_make_glyph_field()
	_saved_position = _world.player.position
	# The pilot keeps flying through the grace period (so the ship can dodge
	# what the doomed enemies still fire); the ship is neutralised at docking.
	_saved_intent = _world.controller.intent_source
	input.active = true
	input.drain()
	if ticker != null:
		ticker.bind(_engine)
		ticker.set_queue(PackedStringArray())
	view.setup(_world.camera_rig(), self)
	_make_autopilot()
	var cancelled := _world.bullets.cancel_all(BulletField.Team.ENEMY)
	if not cancelled.is_empty():
		EventBus.bullets_cancelled.emit(CENTRE, cancelled.size())
	EventBus.typing_segment_started.emit(segment.id)
	EventBus.typing_banner.emit(START_BANNER)
	_sync_ui_state()


func _make_autopilot() -> void:
	_bot = null
	if not (_saved_intent is Autopilot):
		return
	var mistake_rate := HARD_MISTAKE_RATE if _profile.id == &"hard" else MEDIUM_OR_EASIER_MISTAKE_RATE
	var wpm := maxf(_profile.target_wpm * BOT_SKILL, BOT_MIN_WPM) * Settings.instance().typing_speed_scale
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
	_slow_left = maxf(0.0, _slow_left - dt)
	_drain_input()
	_type_with_autopilot(dt)
	_advance_carriers(dt)
	_spawn_ability_carriers()
	_spawn_carriers(dt)
	_fire_glyph_shots(dt)
	if glyph_shots != null:
		glyph_shots.step(dt)
		if _shot_view != null:
			_shot_view.set_shots(glyph_shots.shots())
	if _elapsed >= _segment.duration:
		_finish_segment()


func _drain_input() -> void:
	for token in input.drain():
		_feed_token(token)


func _feed_token(token: String) -> void:
	if token == TypingInput.BACKSPACE_TOKEN:
		_engine.backspace()
		return
	if token == " " and not _profile.require_punctuation:
		return
	var deflected := false
	if not _would_engine_accept(token):
		var ship := _world.player.global_position
		deflected = bool(glyph_shots.try_deflect(token, ship).get("hit", false))
	_engine.feed(token, deflected)


func _would_engine_accept(token: String) -> bool:
	if _engine == null or _profile == null:
		return false
	if _profile.any_key_counts:
		return not _engine.targets().is_empty()
	var key := _normalized_key(token)
	if key.is_empty():
		return false
	var locked := _engine.locked()
	if locked != 0:
		return _engine.remaining(locked).substr(0, 1) == key
	for id in _engine.targets():
		if _engine.remaining(id).substr(0, 1) == key:
			return true
	return false


func _normalized_key(token: String) -> String:
	var out := ""
	for i in token.length():
		var ch := token.substr(i, 1)
		if not _profile.case_sensitive:
			ch = ch.to_lower()
		if not _profile.require_punctuation and not _is_word_char(ch):
			continue
		out += ch
	return out


func _is_word_char(ch: String) -> bool:
	if ch == " ":
		return true
	if ch.to_lower() != ch.to_upper():
		return true
	return ch >= "0" and ch <= "9"


func _type_with_autopilot(dt: float) -> void:
	if _bot == null or _engine == null:
		return
	_bot_deflect_glyph_shots()
	var id := _engine.locked()
	if id == 0:
		id = _most_urgent_target()
	if id == 0:
		return
	for token in _bot.chars_for_tick(_engine.remaining(id), dt):
		_feed_token(token)


## The headless autopilot reacts to glyph shots the way a good player would:
## it types the letter of every shot that reaches the deflect ring.
func _bot_deflect_glyph_shots() -> void:
	if glyph_shots == null:
		return
	var ship := _world.player.global_position
	for shot: Dictionary in glyph_shots.shots():
		if bool(shot["reflected"]):
			continue
		var at: Vector2 = shot["pos"]
		if at.distance_to(ship) <= GlyphShotField.DEFLECT_RADIUS:
			_feed_token(String(shot["letter"]))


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
	var speed_scale := SLOW_SPEED_SCALE if _slow_left > 0.0 else 1.0
	for carrier_any: Variant in carriers.duplicate():
		var carrier := carrier_any as TypingCarrier
		carrier.speed_scale = speed_scale
		carrier.advance(dt)
		var distance: float = carrier.distance_to(ship)
		var urgency := 1.0 - clampf(distance / RING_RADIUS, 0.0, 1.0)
		_engine.set_urgency(carrier.target_id, urgency)
		carrier.set_progress(_engine.progress(carrier.target_id))
		if distance <= HIT_RADIUS:
			var at: Vector2 = carrier.global_position
			_engine.remove_target(carrier.target_id)
			_remove_carrier(carrier)
			_typing_player_hit(at)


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
	var spawn := CENTRE + Vector2(cos(angle) * SPAWN_RADIUS_X, sin(angle) * SPAWN_RADIUS_Y)
	var speed := BASE_APPROACH_SPEED * _profile.approach_speed_mult * Settings.instance().typing_speed_scale * _spawn_time_scale(spawn)
	var carrier := TypingCarrier.new()
	_install_approach(carrier, spawn, target_id)
	carrier.setup(target_id, enemy, word, spawn, CENTRE, speed)
	carrier.speed_scale = SLOW_SPEED_SCALE if _slow_left > 0.0 else 1.0
	add_child(carrier)
	carriers.append(carrier)
	_shot_timers[target_id] = 0.0
	return true


func _spawn_time_scale(spawn: Vector2) -> float:
	return clampf(spawn.distance_to(CENTRE) / SPAWN_REFERENCE_DISTANCE, 0.3, 1.0)


func _install_approach(carrier: TypingCarrier, spawn: Vector2, target_id: int) -> void:
	var path := TypingApproach.create(_approach_id(_segment.approach))
	if path == null:
		return
	path.base_speed = BASE_APPROACH_SPEED * _spawn_time_scale(spawn)
	path.speed_mult = _profile.approach_speed_mult * Settings.instance().typing_speed_scale
	var seed := SeededRng.derive(_rng.seed_value, "typing_approach:%s:%d" % [String(_segment.id), target_id])
	path.setup(spawn, CENTRE, seed)
	# Hex snaps the spawn to a cell, so scale by the point the path really starts at.
	path.base_speed = BASE_APPROACH_SPEED * _spawn_time_scale(path.spawn)
	carrier.approach_source = path
	carrier.approach = Callable(path, "position_at")


func _approach_id(kind: TypingSegmentDef.Approach) -> StringName:
	match kind:
		TypingSegmentDef.Approach.LATTICE:
			return &"lattice"
		TypingSegmentDef.Approach.VEINS:
			return &"veins"
		TypingSegmentDef.Approach.PANELS:
			return &"panels"
		TypingSegmentDef.Approach.HEX:
			return &"hex"
		_:
			return &"lanes"


func _fire_glyph_shots(dt: float) -> void:
	if glyph_shots == null or _engine == null:
		return
	var rate := GLYPH_SHOTS_PER_SECOND * _segment.glyph_shot_rate * _profile.glyph_shot_rate_mult
	if rate <= 0.0:
		return
	var ship := _world.player.global_position
	for carrier in carriers:
		var timer := float(_shot_timers.get(carrier.target_id, 0.0)) + dt * rate
		while timer >= 1.0:
			timer -= 1.0
			_spawn_glyph_shot(carrier, ship)
		_shot_timers[carrier.target_id] = timer


func _spawn_glyph_shot(carrier: TypingCarrier, ship: Vector2) -> void:
	var letter := GlyphShotField.pick_letter(_glyph_rng, _live_first_letters())
	if letter.is_empty():
		return
	glyph_shots.spawn(letter, carrier.global_position, ship, GLYPH_SHOT_SPEED, carrier.target_id)


func _live_first_letters() -> PackedStringArray:
	var out := PackedStringArray()
	if _engine == null:
		return out
	for id in _engine.targets():
		var word := _engine.text(id)
		if not word.is_empty():
			var first := word.substr(0, 1)
			if not out.has(first):
				out.append(first)
	return out


func _typing_player_hit(at: Vector2) -> void:
	var shield_before := _world.controller.shield_hp
	_world._player_hit(at)
	if shield_before > 0 and _world.controller.shield_hp == 0:
		var health := _world.controller.health
		health.invulnerable_time = maxf(health.invulnerable_time, SHIELD_OVERLAP_GRACE)


func _on_glyph_shot_arrived(_id: int, _letter: String) -> void:
	if _world != null and _world.controller != null:
		_typing_player_hit(_world.player.global_position)


func _on_glyph_shot_returned(_id: int, _owner_id: int) -> void:
	if _world != null and _world.ctx.rules != null:
		_world.score.add_overflow(RETURNED_SHOT_POINTS, _world.ctx.rules)


func _on_word_completed(target_id: int, word: String, chips: int) -> void:
	var carrier := _carrier_for(target_id)
	var at := CENTRE
	var enemy: EnemyDef = null
	var ability: StringName = &""
	if carrier != null:
		at = carrier.global_position
		enemy = carrier.enemy
		ability = carrier.ability
		_remove_carrier(carrier)
	if VFX.has_def(&"explode_small"):
		VFX.play(&"explode_small", at)
	if enemy != null:
		var pts := _world.score.add_kill(enemy.points, _world.ctx.rules)
		EventBus.enemy_destroyed.emit(enemy.id, at, pts)
		_world.stats.kills += 1
	var cashout := _cashout_chips(chips)
	if cashout > 0:
		_world.score.add_kill(cashout, _world.ctx.rules)
	_words += 1
	EventBus.typing_word_completed.emit(target_id, word, chips, at)
	if ability != &"":
		_fire_ability(ability)


func _cashout_chips(chips: int) -> int:
	var factor := 1.0 + mult_bonus
	if surge_words_left > 0:
		factor *= 2.0
		surge_words_left -= 1
	return maxi(0, int(round(float(chips) * factor)))


func _carrier_for(target_id: int) -> TypingCarrier:
	for carrier in carriers:
		if carrier.target_id == target_id:
			return carrier
	return null


func _remove_carrier(carrier: TypingCarrier) -> void:
	carriers.erase(carrier)
	_shot_timers.erase(carrier.target_id)
	if tags != null:
		tags.clear_tag(carrier.target_id)
	carrier.queue_free()


func _clear_carriers() -> void:
	for carrier in carriers.duplicate():
		_remove_carrier(carrier)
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
			_grant_shield(int(reward.get("amount", 0)))
		TypingRewardDef.Kind.ABILITY:
			var ability := StringName(reward.get("ability", &""))
			recorded_abilities.append(ability)
			_arm_ability(ability)
		TypingRewardDef.Kind.MULT_BOOST:
			var amount := int(reward.get("amount", 0))
			recorded_mult_boosts.append(amount)
			mult_bonus += float(amount) / 100.0


func _grant_shield(amount: int) -> void:
	var maximum := _world.ctx.rules.i("shield_hits")
	_world.controller.shield_hp = mini(_world.controller.shield_hp + amount, maximum)
	if _world.controller.shield_hp > 0:
		_world.controller.shield.visible = true


func _arm_ability(ability: StringName) -> void:
	if not SUPPORTED_ABILITIES.has(ability) or _armed_abilities.has(ability):
		return
	_armed_abilities[ability] = true
	_ability_queue.append(ability)
	_spawn_ability_carriers()


func _spawn_ability_carriers() -> void:
	if _engine == null or _segment == null:
		return
	for ability in _ability_queue.duplicate():
		if _spawn_ability_carrier(ability):
			_ability_queue.erase(ability)


func _spawn_ability_carrier(ability: StringName) -> bool:
	var word := String(ability)
	if ABILITIES_BANK == null or not ABILITIES_BANK.ability_words.has(word):
		return false
	var target_id := _engine.add_target(word, 0.0)
	if target_id < 0:
		return false
	var angle := _rng.randf() * TAU
	var spawn := CENTRE + Vector2(cos(angle) * SPAWN_RADIUS_X, sin(angle) * SPAWN_RADIUS_Y)
	var speed := BASE_APPROACH_SPEED * _profile.approach_speed_mult * Settings.instance().typing_speed_scale * _spawn_time_scale(spawn)
	var carrier := TypingCarrier.new()
	_install_approach(carrier, spawn, target_id)
	carrier.setup_ability(target_id, ability, word, spawn, CENTRE, speed)
	carrier.speed_scale = SLOW_SPEED_SCALE if _slow_left > 0.0 else 1.0
	add_child(carrier)
	carriers.append(carrier)
	_shot_timers[target_id] = 0.0
	return true


func _fire_ability(ability: StringName) -> void:
	match ability:
		&"mend":
			_grant_shield(1)
		&"purge":
			var cancelled := _world.bullets.cancel_all(BulletField.Team.ENEMY)
			if not cancelled.is_empty():
				EventBus.bullets_cancelled.emit(_world.player.global_position, cancelled.size())
		&"slow":
			_slow_left = SLOW_DURATION
		&"lance":
			_fire_lance()
		&"surge":
			surge_words_left = SURGE_WORD_COUNT


func _fire_lance() -> void:
	var ship := _world.player.global_position
	var candidates := carriers.duplicate()
	candidates.sort_custom(func(a: TypingCarrier, b: TypingCarrier) -> bool:
		return a.distance_to(ship) < b.distance_to(ship))
	var destroyed := 0
	for carrier_any: Variant in candidates:
		var carrier := carrier_any as TypingCarrier
		if destroyed >= 2:
			break
		if carrier.ability != &"":
			continue
		destroyed += 1
		var target_id: int = carrier.target_id
		var word: String = carrier.word
		_engine.remove_target(target_id)
		_on_word_completed(target_id, word, _word_chips(word.length()))


func _word_chips(length: int) -> int:
	var bonus := maxi(0, length - TypingEngine.WORD_CHIP_BONUS_AFTER)
	return TypingEngine.WORD_CHIP_BASE * length + TypingEngine.WORD_CHIP_BONUS_PER_LETTER * bonus


func _finish_segment() -> void:
	var finished_segment := _segment
	var final_stats := stats()
	_clear_carriers()
	if glyph_shots != null:
		glyph_shots.clear()
	if _shot_view != null:
		_shot_view.set_shots([])
	if ticker != null:
		ticker.bind(null)
		ticker.set_queue(PackedStringArray())
	if view != null:
		view.exit()
	input.active = false
	input.drain()
	_world.player.position = _saved_position
	_world.ctx.player_pos = _saved_position
	if _saved_intent != null:
		_world.controller.intent_source = _saved_intent
	_state = State.IDLE
	EventBus.typing_segment_ended.emit(finished_segment.id, final_stats)
	_segment = null
	_sync_ui_state()
