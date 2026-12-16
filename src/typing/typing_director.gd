class_name TypingDirector
extends Node
## Runs TIME-triggered typing segments inside a GameWorld: pauses the wave
## director, clears the field, docks the ship, turns keystrokes into engine
## input, flies word carriers at the ship, draws the typing UI and executes
## the segment's glyph-shot and combo-reward rules.

enum State { IDLE, GRACE, DOCKING, RUNNING }

signal combat_outcome(payload: Dictionary)

const CENTRE := Vector2(640, 360)
const GRACE_SECONDS := 1.5
const BOSS_GRACE_SECONDS := 0.6
const BOSS_ARC_RADIUS := 210.0
const BOSS_ARC_SPREAD := 2.35
const BOSS_CLEAR_HP_MARGIN := 0.001
const DOCK_SECONDS := 0.6
const RING_RADIUS := 700.0
## Carriers appear just outside the pushed-in iris view (half view 512 x 288).
## Word tags are projected onto the canvas, so this ring stays the tuned
## travel distance. Pulling it inward makes glyph shots arrive early.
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
## Type Pew's wave conversion is one runtime-built segment. It deliberately
## outlives the stage; boss phases and the sector result end it instead.
const TYPE_RUN_SEGMENT_ID := &"type_pew_waves"
const TYPE_RUN_DURATION := 9999.0
const WAVE_Y_REFERENCE := 320.0
const GENERATED_PHASE_DURATION := 45.0
const GENERATED_PHRASE_TIME := 24.0
const GENERATED_DAMAGE_PER_WORD := 0.08
const GENERATED_WORDS_PER_PHASE := 3
const GENERATED_PHRASE_COUNT := 5
const GENERATED_FALLBACK_PHRASES := [
	"Type the shining key.",
	"Break the silent circuit.",
	"Open the neon gate.",
	"Speak the final word.",
	"Carry the light onward.",
]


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
			var pos := TypingFlight.project(shot["pos"])
			var letter := String(shot["letter"])
			var colour := REFLECTED_COLOUR if bool(shot["reflected"]) else NORMAL_COLOUR
			if not bool(shot["reflected"]) and pos.distance_to(CENTRE) <= GlyphShotField.DEFLECT_RADIUS:
				colour = Palette.DANGER
				draw_arc(pos, SHOT_RADIUS + 5, 0, TAU, 24, colour, 2.5, true)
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
## True while a modal panel (shop, boon, results) owns the keyboard. Typing UI
## and typing input both stand down so the panel receives 1-3, R and Enter.
var modal_open := false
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
var _boss_segments: Array[TypingSegmentDef] = []
var _boss_triggered: Dictionary = {}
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
var flight: TypingFlight
var _ability_queue: Array[StringName] = []
var _armed_abilities: Dictionary = {}
var _slow_left := 0.0
var _boss_entity: Entity
var _boss_brain: BossBrain
var _boss_phase: TypingBossPhase
var _boss_rules: Dictionary = {}
var _boss_target_kind: Dictionary = {}
var _boss_damage_order: Array[int] = []
var _boss_bonus_index := 0
## Type Pew mode. Wave spawns are queued because the opening dock can still be
## in progress when the first authored wave time arrives.
var _typing_run := false
var _type_run_intent_captured := false
var _wave_spawn_queue: Array[Dictionary] = []
## target_id -> formation/elite metadata for a carrier converted from a wave.
var _carrier_formations: Dictionary = {}
var _combat_bridge := TypingCombatBridge.new()


func setup(p_world: GameWorld) -> void:
	_world = p_world
	if not _combat_bridge.outcome_resolved.is_connected(_apply_combat):
		_combat_bridge.outcome_resolved.connect(_apply_combat)
	_combat_bridge.end()
	if input == null:
		input = TypingInput.new()
		input.name = "TypingInput"
		add_child(input)
	input.active = false
	input.modal_open = false
	modal_open = false
	if not EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.connect(_on_pause_toggled)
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
	_boss_segments.clear()
	_boss_triggered.clear()
	_clear_boss_runtime()
	_typing_run = false
	_type_run_intent_captured = false
	_wave_spawn_queue.clear()
	_carrier_formations.clear()
	_sync_ui_state()


func set_typing_run(value: bool) -> void:
	_typing_run = value


func typing_run_enabled() -> bool:
	return _typing_run


## StageDirector spawn hook. Returning true consumes the normal spawn; the
## enemy is represented by a typing carrier as soon as live-word capacity opens.
func accept_wave_spawn(enemy: EnemyDef, at: Vector2, _mirror: bool, formation_id: int,
		formation_drop: bool, elite: bool = false) -> bool:
	if not _typing_run or enemy == null:
		return false
	_wave_spawn_queue.append({
		"enemy": enemy,
		"at": at,
		"formation": formation_id,
		"formation_drop": formation_drop,
		"elite": elite,
	})
	return true


## Carriers and queued wave conversions are the Type Pew form of live wave
## enemies, so the director's normal end-of-wave grace still applies to them.
func type_run_enemies_alive() -> int:
	return (carriers.size() + _wave_spawn_queue.size()) if _typing_run else 0


func is_active() -> bool:
	return _state != State.IDLE


## Single source of truth for the typing overlay: it only shows while a segment
## runs and no modal panel (or the pause menu) is in front of it.
static func typing_ui_visible(active: bool, p_modal_open: bool) -> bool:
	return active and not p_modal_open


## Opens or closes the modal gate. Re-syncs immediately because tick() stops
## once RunController clears world.running.
func set_modal_open(value: bool) -> void:
	modal_open = value
	if input != null:
		input.modal_open = value
		if value:
			input.drain()
	_sync_ui_state()


func _tree_paused() -> bool:
	var tree := get_tree()
	return tree != null and tree.paused


func _on_pause_toggled(_paused: bool) -> void:
	_sync_ui_state()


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
			var due := _make_type_run_segment() if _typing_run else _take_due_segment()
			if due == null and not _typing_run:
				due = _take_due_boss_segment()
			if due != null and not _world.finished:
				_begin_segment(due)
		State.GRACE:
			_grace_left -= dt
			if _grace_left <= 0.0:
				if not _is_boss_segment(_segment):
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
			if _is_boss_segment(_segment):
				_cancel_boss_enemy_bullets()
			_dock_elapsed += dt
			var t := clampf(_dock_elapsed / DOCK_SECONDS, 0.0, 1.0)
			_world.player.position = _dock_from.lerp(CENTRE, t)
			if t >= 1.0:
				_world.player.position = CENTRE
				_state = State.RUNNING
				_elapsed = 0.0
				_spawn_timer = 0.0
				if _boss_runtime_active():
					_spawn_boss_phrase_words()
		State.RUNNING:
			_run_tick(dt)
	if _state == State.RUNNING:
		var focus := _engine.locked()
		if focus == 0:
			focus = _most_urgent_target()
		flight.follow(dt, _world.controller.sprite, _carrier_for(focus), _engine.locked() != 0,
			glyph_shots.count() > 0, view.reduced_motion)
		view.lead = flight.pan
		ticker.focus_id = focus
		tags.focus_id = focus
	elif flight != null:
		flight.linger(dt)
	if view != null:
		view.tick(dt)
	_sync_ui_state()
	# Type Pew's wave state needs the StageDirector clock to keep moving so
	# authored wave times, the warning and the boss still happen. Boss typing
	# phases own the clock exactly like ordinary typing segments.
	if _typing_run and not _is_boss_segment(_segment):
		return false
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
		_shot_view.z_index = 23
		add_child(_shot_view)
	if flight == null:
		flight = TypingFlight.new()
		flight.name = "TypingFlight"
		flight.z_index = 21
		add_child(flight)
	flight.reset()
	view.lead = Vector2.ZERO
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
		tags.text_scale = settings.typing_text_scale
	if view != null:
		view.reduced_motion = reduced


func _make_glyph_field() -> void:
	glyph_shots = GlyphShotField.new()
	glyph_shots.case_sensitive = _profile != null and _profile.case_sensitive
	glyph_shots.arrived.connect(_on_glyph_shot_arrived)
	glyph_shots.returned.connect(_on_glyph_shot_returned)
	glyph_shots.deflected.connect(flight.deflect)
	if _shot_view != null:
		_shot_view.set_shots([])


func _sync_ui_state() -> void:
	var active := is_active()
	var ui_visible := typing_ui_visible(active, modal_open) and not _tree_paused()
	if ui_layer != null:
		ui_layer.visible = ui_visible
	if ticker != null:
		ticker.visible = ui_visible
	if tags != null:
		tags.visible = ui_visible
	if _shot_view != null:
		_shot_view.visible = ui_visible and glyph_shots != null and glyph_shots.count() > 0
	if flight != null:
		# The typing chrome hides when the segment ends. The closing shot is
		# world-space feedback, so it keeps drawing until the burst expires.
		var blocked := modal_open or _tree_paused()
		flight.visible = (ui_visible and _state == State.RUNNING) \
			or (flight.showing_discharge() and not blocked)
	if not ui_visible:
		return
	_apply_accessibility()
	_update_word_tags()
	_update_readout()


func _update_word_tags() -> void:
	if tags == null or _engine == null:
		return
	tags.view_camera = _world.camera_rig() if _world != null else null
	for carrier in carriers:
		tags.set_tag(carrier.target_id, carrier.word, _engine.progress(carrier.target_id),
			carrier.global_position, carrier.locked, _boss_target_kind.get(carrier.target_id, carrier.ability))
	tags.set_locked(_engine.locked())


func _update_readout() -> void:
	if ticker == null or _engine == null:
		return
	ticker.boss = _boss_runtime_active()
	ticker.lives = _world.lives
	ticker.any_key = _profile.any_key_counts
	ticker.seconds = _boss_phase.remaining_time() if ticker.boss else (
		-1.0 if _typing_run else _segment.duration - _elapsed)
	ticker.reflected = flight.deflect_left > 0.0
	ticker.deflect_key = ""
	var nearest := GlyphShotField.DEFLECT_RADIUS
	for shot: Dictionary in _shot_view.shots:
		if shot["reflected"]:
			continue
		var distance := CENTRE.distance_to(shot["pos"])
		if distance <= nearest and not _would_engine_accept(shot["letter"]):
			nearest = distance
			ticker.deflect_key = shot["letter"]


func _configure_stage_if_needed() -> void:
	if _world.stage == _stage and _world.sector_index == _sector_index:
		return
	# A sector boundary must not keep the dock's neutral pilot. That intent
	# has no fire and no move, and the same ship is used for the next region.
	_abort_for_new_sector()
	_stage = _world.stage
	_sector_index = _world.sector_index
	_stage_clock = 0.0
	_next_segment = 0
	_time_segments.clear()
	_boss_segments.clear()
	_boss_triggered.clear()
	if _stage != null:
		for segment in _stage.typing_segments:
			if segment != null and segment.trigger == TypingSegmentDef.Trigger.TIME:
				_time_segments.append(segment)
			elif segment != null:
				_boss_segments.append(segment)
		_time_segments.sort_custom(func(a: TypingSegmentDef, b: TypingSegmentDef) -> bool:
			return a.at_time < b.at_time)
	_add_type_run_boss_segments()
	_type_run_intent_captured = false
	_wave_spawn_queue.clear()
	_carrier_formations.clear()
	_rng = _world.ctx.rng.child("typing") if _world.ctx.rng != null else SeededRng.new(1)


func _first_time_segment() -> TypingSegmentDef:
	return _time_segments[0] if not _time_segments.is_empty() else null


## The wave half of Type Pew is the level's first TIME segment with its clock
## removed: same word bank, approach style, live-word cap and difficulty
## response, but spawn order comes from the WaveDef timeline instead of the
## segment's random roster picker.
func _make_type_run_segment() -> TypingSegmentDef:
	var template := _first_time_segment()
	if template == null or template.word_bank == null:
		return null
	var segment := template.duplicate(true) as TypingSegmentDef
	segment.id = TYPE_RUN_SEGMENT_ID
	segment.at_time = 0.0
	segment.duration = TYPE_RUN_DURATION
	return segment


## In Type Pew every boss hp phase is a typing phase. Authored boss segments
## stay authoritative for phases that have one; missing phase indexes are
## runtime copies of that boss's authored typing data (or a small data-driven
## fallback built from the same word bank), never a second content set.
func _add_type_run_boss_segments() -> void:
	if not _typing_run or _stage == null:
		return
	_add_generated_boss_segments_for(_stage.mid_boss, TypingSegmentDef.Trigger.MID_BOSS_PHASE, &"type_pew_mid")
	for extra in _stage.extra_mid_bosses:
		_add_generated_boss_segments_for(extra, TypingSegmentDef.Trigger.MID_BOSS_PHASE, &"type_pew_mid")
	_add_generated_boss_segments_for(_stage.boss, TypingSegmentDef.Trigger.BOSS_PHASE, &"type_pew_boss")


func _add_generated_boss_segments_for(boss_def: BossDef, trigger: int, prefix: StringName) -> void:
	if boss_def == null:
		return
	for phase_index in boss_def.phases.size():
		if _has_boss_segment(trigger, phase_index):
			continue
		var template := _boss_template_for(trigger)
		if template == null:
			template = _boss_template_for(TypingSegmentDef.Trigger.MID_BOSS_PHASE)
		if template == null:
			template = _boss_template_for(TypingSegmentDef.Trigger.BOSS_PHASE)
		var generated: TypingSegmentDef = null
		if template != null:
			generated = template.duplicate(true) as TypingSegmentDef
		else:
			generated = _fallback_boss_segment()
		if generated == null or generated.phase == null:
			continue
		generated.id = StringName("%s_%d" % [String(prefix), phase_index])
		generated.trigger = trigger
		generated.phase_index = phase_index
		generated.duration = maxf(generated.duration, GENERATED_PHASE_DURATION)
		_boss_segments.append(generated)


func _has_boss_segment(trigger: int, phase_index: int) -> bool:
	for segment in _boss_segments:
		if segment != null and segment.trigger == trigger and segment.phase_index == phase_index:
			return true
	return false


func _boss_template_for(trigger: int) -> TypingSegmentDef:
	for segment in _boss_segments:
		if segment != null and segment.trigger == trigger and segment.phase != null:
			return segment
	return null


func _fallback_boss_segment() -> TypingSegmentDef:
	var time_segment := _first_time_segment()
	if time_segment == null or time_segment.word_bank == null:
		return null
	var segment := TypingSegmentDef.new()
	segment.id = &"type_pew_generated"
	segment.duration = GENERATED_PHASE_DURATION
	segment.approach = time_segment.approach
	segment.word_bank = time_segment.word_bank
	segment.max_live_words = time_segment.max_live_words
	segment.glyph_shot_rate = 0.0
	var phase := TypingPhaseDef.new()
	phase.mechanic = TypingPhaseDef.Mechanic.PASSCODE
	phase.phrases = _generated_phrases(time_segment.word_bank)
	phase.damage_per_word = GENERATED_DAMAGE_PER_WORD
	phase.phrase_time = GENERATED_PHRASE_TIME
	phase.words_per_phase = GENERATED_WORDS_PER_PHASE
	segment.phase = phase
	return segment


func _generated_phrases(bank: WordBankDef) -> PackedStringArray:
	var out := PackedStringArray()
	if bank != null:
		for i in mini(GENERATED_PHRASE_COUNT, bank.phrases.size()):
			out.append(bank.phrases[i])
	if out.is_empty():
		out = PackedStringArray(GENERATED_FALLBACK_PHRASES)
	return out


## The stage's opening grace window, from StageDef. Type Pew is exempt.
func _in_start_grace() -> bool:
	if _typing_run:
		return false
	var grace := _stage.typing_grace_time if _stage != null else 0.0
	return _stage_clock < grace


## Takes the next due TIME segment in at_time order. Disabled segments are
## consumed here too, so they stay skipped if the setting is later re-enabled.
## During the stage's start grace nothing is consumed: segments stay pending
## and begin normally once the grace has elapsed.
func _take_due_segment() -> TypingSegmentDef:
	if _typing_run or _in_start_grace():
		return null
	# Timed typing docks the pilot but does not hold boss guns or movement.
	# Leave it queued while a boss owns the arena; boss-phase typing can still run.
	if _world != null and ((is_instance_valid(_world.boss) and not _world.boss.dead) \
			or (is_instance_valid(_world.mid_boss) and not _world.mid_boss.dead)):
		return null
	while _next_segment < _time_segments.size():
		var segment := _time_segments[_next_segment]
		if segment.at_time > _stage_clock:
			return null
		_next_segment += 1
		if Settings.instance().typing_segments_enabled:
			return segment
	return null


func _begin_segment(segment: TypingSegmentDef) -> void:
	_clear_carriers()
	flight.reset()
	_world.controller.options.visible = false
	view.lead = Vector2.ZERO
	_elapsed = 0.0
	if glyph_shots != null:
		glyph_shots.clear()
	_segment = segment
	_combat_bridge.begin(segment)
	_state = State.GRACE
	_grace_left = BOSS_GRACE_SECONDS if _is_boss_segment(segment) else GRACE_SECONDS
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
	_clear_boss_runtime()
	if _is_boss_segment(segment):
		_setup_boss_segment(segment)
	_make_glyph_field()
	# Type Pew nests boss phases inside its continuous wave state. Capture the
	# pilot's real intent and position only at the outermost entry; otherwise
	# the neutral dock intent would replace the autopilot/human forever.
	if not _typing_run or not _type_run_intent_captured:
		_saved_position = _world.player.position
		_saved_intent = _world.controller.intent_source
		_type_run_intent_captured = true
	# The pilot keeps flying through the grace period (so the ship can dodge
	# what the doomed enemies still fire); the ship is neutralised at docking.
	input.active = true
	input.drain()
	if ticker != null:
		ticker.bind(_engine)
		ticker.set_queue(PackedStringArray())
		ticker.set_banner(START_BANNER)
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
	_engine.target_locked.connect(func(id: int) -> void:
		_combat_bridge.note_target_locked(id, _elapsed))
	_engine.letter_accepted.connect(func(id: int, index: int, ch: String) -> void:
		_combat_bridge.note_letter(id)
		var carrier := _carrier_for(id)
		if carrier != null:
			flight.fire(carrier.global_position, index + 1 == carrier.word.length())
		EventBus.typing_letter.emit(id, index, ch))
	_engine.mistake.connect(func(id: int, expected: String, got: String) -> void:
		_combat_bridge.note_mistake(id)
		flight.error_left = 0.32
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
	if _typing_run and not _is_boss_segment(_segment):
		var due := _take_due_boss_segment()
		if due != null:
			_begin_segment(due)
			return
		if _world.finished:
			_finish_segment()
			return
	_elapsed += dt
	_slow_left = maxf(0.0, _slow_left - dt)
	_drain_input()
	_type_with_autopilot(dt)
	_advance_carriers(dt)
	_spawn_ability_carriers()
	if _boss_runtime_active():
		_run_boss_tick(dt)
		if _state != State.RUNNING or _segment == null:
			return
	else:
		if _typing_run:
			_spawn_wave_carriers()
		else:
			_spawn_carriers(dt)
		_fire_glyph_shots(dt)
	if glyph_shots != null:
		glyph_shots.step(dt)
		if _shot_view != null:
			_shot_view.set_shots(glyph_shots.shots())
	if _elapsed >= _segment.duration and not (_typing_run and _is_boss_segment(_segment)):
		_finish_segment()


func _is_boss_segment(segment: TypingSegmentDef) -> bool:
	return segment != null and segment.trigger != TypingSegmentDef.Trigger.TIME


func _take_due_boss_segment() -> TypingSegmentDef:
	var gate_closed := _in_start_grace()
	var enabled := Settings.instance().typing_segments_enabled or _typing_run
	for segment in _boss_segments:
		if segment == null or segment.phase == null:
			continue
		var boss := _boss_for_segment(segment)
		if boss == null or not is_instance_valid(boss) or boss.dead:
			continue
		var brain := boss.get_component(BossBrain) as BossBrain
		if brain == null or brain.is_entering() or brain.phase_index != segment.phase_index:
			continue
		var key := "%s|%s|%d" % [String(segment.id), str(boss.get_instance_id()), segment.phase_index]
		if _boss_triggered.has(key):
			continue
		_boss_triggered[key] = true
		if enabled and not gate_closed:
			return segment
	return null


func _boss_for_segment(segment: TypingSegmentDef) -> Entity:
	if segment == null or _world == null:
		return null
	if segment.trigger == TypingSegmentDef.Trigger.MID_BOSS_PHASE:
		return _world.mid_boss
	return _world.boss


func _setup_boss_segment(segment: TypingSegmentDef) -> void:
	_boss_entity = _boss_for_segment(segment)
	if _boss_entity == null or not is_instance_valid(_boss_entity):
		return
	_boss_brain = _boss_entity.get_component(BossBrain) as BossBrain
	if _boss_brain == null or segment.phase == null:
		_boss_entity = null
		return
	_boss_phase = TypingBossPhase.new()
	_boss_phase.setup(segment.phase)
	_boss_rules = TypingMechanicRules.rules_for(segment.phase.mechanic)
	_boss_bonus_index = 0
	_engine.allow_shared_first = true
	_boss_brain.set_typing_hold(true)


func _boss_runtime_active() -> bool:
	return _is_boss_segment(_segment) and _boss_phase != null and _boss_brain != null


func _run_boss_tick(dt: float) -> void:
	if _boss_entity == null or not is_instance_valid(_boss_entity) or _boss_entity.dead:
		_finish_segment()
		return
	_cancel_boss_enemy_bullets()
	_boss_phase.step(dt)
	_update_boss_lock_flags()
	if _boss_phase.timed_out():
		if _segment.phase.fail_pattern != null:
			_boss_brain.fire_pattern(_segment.phase.fail_pattern, _world.ctx)
		_boss_phase.restart_phrase()
		_spawn_boss_phrase_words()
	if _boss_phase.done():
		_advance_boss_phase_by_hp()
		_finish_segment()
	elif not _boss_phase.timed_out() and not _has_live_boss_damage_word() and not _boss_phase.current_phrase().is_empty():
		_spawn_boss_phrase_words()


func _cancel_boss_enemy_bullets() -> void:
	if _state == State.RUNNING and not _boss_has_escorts():
		return
	var cancelled := _world.bullets.cancel_all(BulletField.Team.ENEMY)
	if not cancelled.is_empty():
		EventBus.bullets_cancelled.emit(CENTRE, cancelled.size())


func _boss_has_escorts() -> bool:
	if _world == null or _boss_entity == null:
		return false
	for e: Entity in _world.ctx.enemies:
		if e == _boss_entity or e == _world.boss or e == _world.mid_boss:
			continue
		if not e.dead:
			return true
	return false


func _spawn_boss_phrase_words() -> void:
	if _engine == null or _boss_phase == null or _segment == null:
		return
	_clear_boss_targets()
	var words := TypingMechanicRules.phrase_words(_boss_phase.current_phrase())
	if words.is_empty():
		return
	var bonus_words := PackedStringArray()
	var bonus_count := int(_boss_rules.get("bonus_words", 0))
	if _segment.word_bank != null:
		for i in bonus_count:
			var bonus := TypingMechanicRules.bonus_word_for(_segment.word_bank.words, _boss_bonus_index)
			_boss_bonus_index += 1
			if not bonus.is_empty():
				bonus_words.append(bonus)
	var before: Dictionary = {}
	for existing in _engine.targets():
		before[int(existing)] = true
	if bool(_boss_rules.get("sequential", false)):
		_engine.add_phrase(words, 0.0)
	else:
		for word in words:
			_engine.add_target(word, 0.0)
	var damage_ids: Array[int] = []
	for existing in _engine.targets():
		var id := int(existing)
		if not before.has(id):
			damage_ids.append(id)
	var entries: Array[Dictionary] = []
	for id in damage_ids:
		entries.append({"id": id, "kind": &"damage"})
	for bonus in bonus_words:
		var bonus_id := _engine.add_target(bonus, 0.0)
		if bonus_id >= 0:
			entries.append({"id": bonus_id, "kind": &"bonus"})
	var total := entries.size()
	for index in total:
		var entry: Dictionary = entries[index]
		var target_id := int(entry["id"])
		var kind := StringName(entry["kind"])
		var at := _boss_arc_position(index, total)
		var carrier := TypingCarrier.new()
		carrier.setup(target_id, null, _engine.text(target_id), at, at, 0.0)
		add_child(carrier)
		carriers.append(carrier)
		_boss_target_kind[target_id] = kind
		if kind == &"damage":
			_boss_damage_order.append(target_id)
	_update_boss_lock_flags()


func _has_live_boss_damage_word() -> bool:
	for id in _boss_damage_order:
		if _engine_has_target(id):
			return true
	return false


func _boss_arc_position(index: int, count: int) -> Vector2:
	var angle := -PI * 0.5
	if count > 1:
		angle += (float(index) / float(count - 1) - 0.5) * BOSS_ARC_SPREAD
	return CENTRE + Vector2(cos(angle), sin(angle)) * BOSS_ARC_RADIUS


func _clear_boss_targets() -> void:
	if _engine != null:
		for key in _boss_target_kind.keys():
			var id := int(key)
			_engine.remove_target(id)
			var carrier := _carrier_for(id)
			if carrier != null:
				_remove_carrier(carrier)
	_boss_target_kind.clear()
	_boss_damage_order.clear()


func _engine_has_target(target_id: int) -> bool:
	if _engine == null:
		return false
	for existing in _engine.targets():
		if int(existing) == target_id:
			return true
	return false


func _update_boss_lock_flags() -> void:
	if not _boss_runtime_active() or _engine == null:
		return
	var simultaneous := maxi(1, int(_boss_rules.get("simultaneous", 1)))
	if bool(_boss_rules.get("sequential", false)):
		simultaneous = 1
	var unlocked: Dictionary = {}
	var seen := 0
	for id in _boss_damage_order:
		if not _engine_has_target(id):
			continue
		seen += 1
		if seen <= simultaneous:
			unlocked[id] = true
	for carrier in carriers:
		if not _boss_target_kind.has(carrier.target_id):
			carrier.set_locked(false)
			continue
		var is_damage := StringName(_boss_target_kind[carrier.target_id]) == &"damage"
		carrier.set_locked(is_damage and not unlocked.has(carrier.target_id))


func _boss_target_is_unlocked(target_id: int) -> bool:
	if not _boss_runtime_active() or not _boss_target_kind.has(target_id):
		return true
	if StringName(_boss_target_kind[target_id]) == &"bonus":
		return true
	var simultaneous := maxi(1, int(_boss_rules.get("simultaneous", 1)))
	if bool(_boss_rules.get("sequential", false)):
		simultaneous = 1
	var seen := 0
	for id in _boss_damage_order:
		if not _engine_has_target(id):
			continue
		seen += 1
		if id == target_id:
			return seen <= simultaneous
	return false


func _complete_boss_damage_word() -> void:
	if not _boss_runtime_active() or _boss_entity == null or not is_instance_valid(_boss_entity):
		return
	_boss_phase.word_done()
	var health := _boss_entity.health()
	if health != null:
		_world.damage_boss_typing(_boss_entity, health.max_hp * _segment.phase.damage_per_word)
	_update_boss_lock_flags()


func _complete_boss_bonus_word() -> void:
	if _boss_phase != null:
		_boss_phase.bonus_done()


func _advance_boss_phase_by_hp() -> void:
	if _boss_entity == null or not is_instance_valid(_boss_entity) or _boss_entity.dead:
		return
	var def := _boss_entity.def as BossDef
	var health := _boss_entity.health()
	if def == null or health == null or _segment.phase_index < 0 or _segment.phase_index >= def.phases.size():
		return
	var threshold := 0.0
	if _segment.phase_index + 1 < def.phases.size():
		threshold = def.phases[_segment.phase_index + 1].starts_below
	var target_hp := health.max_hp * (threshold - BOSS_CLEAR_HP_MARGIN)
	var amount := health.hp - target_hp
	if amount > 0.0:
		_world.damage_boss_typing(_boss_entity, amount)


func _release_boss() -> void:
	if _boss_brain != null and is_instance_valid(_boss_brain):
		_boss_brain.set_typing_hold(false)


func _clear_boss_runtime() -> void:
	_boss_entity = null
	_boss_brain = null
	_boss_phase = null
	_boss_rules.clear()
	_boss_target_kind.clear()
	_boss_damage_order.clear()
	_boss_bonus_index = 0


func _drain_input() -> void:
	if modal_open:
		input.drain()
		return
	for token in input.drain():
		_feed_token(token)


func _feed_token(token: String) -> void:
	if token == TypingInput.BACKSPACE_TOKEN:
		_engine.backspace()
		return
	if token == " " and not _profile.require_punctuation:
		return
	if _token_hits_locked_boss_word(token):
		return
	var deflected := false
	if not _would_engine_accept(token):
		var ship := _world.player.global_position
		deflected = bool(glyph_shots.try_deflect(token, ship).get("hit", false))
	_engine.feed(token, deflected)


func _token_hits_locked_boss_word(token: String) -> bool:
	if (not _boss_runtime_active() or _engine == null or _engine.locked() != 0 or _profile == null
			or _profile.any_key_counts):
		return false
	var key := _normalized_key(token)
	if key.is_empty():
		return false
	var locked_match := false
	for id in _engine.targets():
		var target_id := int(id)
		if _engine.remaining(target_id).substr(0, 1) != key:
			continue
		if _boss_target_is_unlocked(target_id):
			return false
		locked_match = true
	return locked_match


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
		if carrier.locked:
			continue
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


## Drains wave conversions. The StageDirector has already applied the
## WaveDef's authored time; the queue only waits for live-word capacity or a lockable first letter.
## A word the player can type. Falls back through the bank so a tight
## difficulty band or a crowded first-letter set cannot leave the segment blank.
func _pick_word() -> String:
	if _segment == null or _segment.word_bank == null or _profile == null or _engine == null:
		return ""
	if _combat_bridge.active():
		return _combat_bridge.pick_word(
			_profile.min_word_len, _profile.max_word_len, _rng, _engine.first_letters_in_use()
		)
	var bank := _segment.word_bank
	var word := bank.pick(_rng, _profile.min_word_len, _profile.max_word_len, _engine.first_letters_in_use())
	if word.is_empty():
		word = bank.pick(_rng, _profile.min_word_len, _profile.max_word_len)
	if word.is_empty():
		word = bank.pick(_rng, 1, 64)
	if word.is_empty() and not bank.words.is_empty():
		word = bank.words[_rng.randi_range(0, bank.words.size() - 1)]
	return word


func _spawn_wave_carriers() -> void:
	if _segment == null:
		return
	while not _wave_spawn_queue.is_empty() and carriers.size() < _segment.max_live_words:
		var item: Dictionary = _wave_spawn_queue[0]
		if not _spawn_wave_carrier(item):
			break
		_wave_spawn_queue.pop_front()


func _spawn_wave_carrier(item: Dictionary) -> bool:
	var enemy := item.get("enemy") as EnemyDef
	if enemy == null or _segment == null or _segment.word_bank == null or _engine == null:
		return false
	var word := _pick_word()
	if word.is_empty():
		return false
	var target_id := _engine.add_target(word, 0.0)
	if target_id < 0:
		return false
	var authored: Vector2 = item.get("at", CENTRE)
	var spawn := _wave_spawn_position(authored)
	var speed := BASE_APPROACH_SPEED * _profile.approach_speed_mult * Settings.instance().typing_speed_scale * _spawn_time_scale(spawn)
	var carrier := TypingCarrier.new()
	_install_approach(carrier, spawn, target_id)
	carrier.setup(target_id, enemy, word, spawn, CENTRE, speed)
	carrier.speed_scale = SLOW_SPEED_SCALE if _slow_left > 0.0 else 1.0
	add_child(carrier)
	carriers.append(carrier)
	_shot_timers[target_id] = 0.0
	_carrier_formations[target_id] = {
		"formation": int(item.get("formation", -1)),
		"elite": bool(item.get("elite", false)),
	}
	return true


## A whole formation often snaps to a single approach lane. Keep the
## authored heading when clear, then fan out by the smallest free spoke.
## Rotating the spawn preserves travel distance and consumes no RNG.
func _wave_spawn_position(at: Vector2) -> Vector2:
	var side := -1.0 if at.x < CENTRE.x else 1.0
	var y := clampf((at.y - CENTRE.y) / WAVE_Y_REFERENCE, -1.0, 1.0)
	var offset := Vector2(side * SPAWN_RADIUS_X, y * SPAWN_RADIUS_Y)
	var step := TAU / ApproachLanes.SPOKES
	var heading := snappedf(offset.angle(), step) if _segment.approach == TypingSegmentDef.Approach.LANES else offset.angle()
	var best := heading
	var widest := -1.0
	for i in ApproachLanes.SPOKES:
		var spoke := ceili(i * 0.5) * (1 if i % 2 else -1)
		var angle := heading + step * spoke
		var clearance := PI
		for other in carriers:
			var bearing := (other.position - CENTRE).angle()
			clearance = minf(clearance, absf(angle_difference(bearing, angle)))
		if clearance > widest:
			widest = clearance
			best = angle
		if clearance > step * 0.7:
			break
	return CENTRE + Vector2.from_angle(best) * offset.length()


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
	var word := _pick_word()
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
	var formation_id := -1
	var elite := false
	var boss_kind := StringName(_boss_target_kind.get(target_id, &""))
	var wave_kill := false
	if carrier != null:
		at = TypingFlight.project(carrier.global_position)
		enemy = carrier.enemy
		ability = carrier.ability
		var meta: Dictionary = _carrier_formations.get(target_id, {})
		wave_kill = not meta.is_empty()
		formation_id = int(meta.get("formation", -1))
		elite = bool(meta.get("elite", false))
		_remove_carrier(carrier)
	if enemy == null and VFX.has_def(&"explode_small"):
		VFX.play(&"explode_small", at)
	if enemy != null:
		if wave_kill:
			# The logical start of a pincer may be beyond the pickup cull
			# plane. Release loot at the visible kill, not behind that plane.
			_world.score_typing_kill(enemy, at, formation_id, elite)
		else:
			var pts := _world.score.add_kill(enemy.points, _world.ctx.rules)
			EventBus.enemy_destroyed.emit(enemy.id, at, pts)
			_world.stats.kills += 1
	var cashout := _cashout_chips(chips)
	if cashout > 0:
		_world.score.add_kill(cashout, _world.ctx.rules)
	_words += 1
	EventBus.typing_word_completed.emit(target_id, word, chips, at)
	if _combat_bridge.active():
		_combat_bridge.complete_word(target_id, word, _combat_build(), _elapsed)
	if boss_kind == &"damage":
		_complete_boss_damage_word()
		# The closing letter can release the dock this same tick. Let a
		# pooled discharge outlive the HUD and carry the hit to the core.
		if _boss_runtime_active() and _boss_phase.done() and is_instance_valid(_boss_entity) \
				and not view.reduced_motion:
			var def := _boss_entity.def as BossDef
			var core := _boss_entity.global_position + def.scaled_core_offset()
			VFX.play(&"chain_arc", at, {"points": PackedVector2Array([CENTRE, at, core])})
	elif boss_kind == &"bonus":
		_complete_boss_bonus_word()
	if ability != &"":
		_fire_ability(ability)


## Keep effects local to the typing field. Bonus points bypass the kill combo.
func _apply_combat(result: Dictionary) -> void:
	var bonus := 0
	match int(result.kind):
		TypingCombatRules.Kind.REFLECT:
			glyph_shots.reflect_nearest(_world.player.global_position, int(result.redirects))
		TypingCombatRules.Kind.CHARGE:
			surge_words_left = maxi(surge_words_left, 1 + int(result.charge_stage))
			bonus = RETURNED_SHOT_POINTS * (1 + int(result.charge_stage))
		TypingCombatRules.Kind.PRIORITY:
			if bool(result.priority):
				_spawn_timer += float(result.priority_bonus) - 1.0
		TypingCombatRules.Kind.CHAIN:
			var links := 0
			for carrier in carriers:
				if links >= int(result.chain_depth):
					break
				_shot_timers[carrier.target_id] = 0.0
				links += 1
			bonus = RETURNED_SHOT_POINTS * links
		TypingCombatRules.Kind.WEAKPOINT:
			if bool(result.weakpoint_hit):
				# Pierce one additional carrier without recursively completing its word.
				var target := _carrier_for(_most_urgent_target())
				if target != null and target.ability == &"":
					_engine.remove_target(target.target_id)
					VFX.play(&"explode_small", target.global_position)
					_remove_carrier(target)
				bonus = roundi(RETURNED_SHOT_POINTS * float(result.weakpoint_mult) * float(result.damage_mult))
		TypingCombatRules.Kind.BRANCH:
			_world.set_meta(&"typing_branch", true)
		TypingCombatRules.Kind.RECOVERY:
			_slow_left = maxf(_slow_left, float(result.timer_mult) * BASE_SPAWN_INTERVAL)
	if bonus > 0:
		_world.score.add_overflow(bonus, _world.ctx.rules)
	var banner := String(result.kind_name)
	if banner == "BRANCH":
		banner = "UPPER ROUTE OPEN"
	if ticker != null:
		ticker.set_banner(banner)
	EventBus.typing_banner.emit(banner)
	combat_outcome.emit(result)


func _combat_build() -> Dictionary:
	var weapon_id: StringName = &""
	var element_id: StringName = &""
	if _world != null and _world.controller != null:
		var weapons := _world.controller.weapons
		var receiver := _world.controller.receiver
		if weapons != null and receiver != null and receiver.bar != null:
			var weapon := weapons.main_weapon(receiver.bar)
			if weapon != null:
				weapon_id = weapon.id
				element_id = weapon.essence
	return TypingCombatBridge.build_ids(weapon_id, weapon_id, element_id)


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
	_carrier_formations.erase(carrier.target_id)
	if tags != null:
		tags.clear_tag(carrier.target_id)
	carrier.queue_free()


func _clear_carriers() -> void:
	for carrier in carriers.duplicate():
		_remove_carrier(carrier)
	carriers.clear()
	_carrier_formations.clear()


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


## Drops an in-progress segment when the stage changes. Type Pew's boss
## finish would otherwise start another segment and keep the neutral intent.
func _abort_for_new_sector() -> void:
	if not is_active():
		return
	var saved: Variant = _saved_intent
	var was_run := _typing_run
	_typing_run = false
	_finish_segment()
	_typing_run = was_run
	if is_active():
		_state = State.IDLE
		_segment = null
	if _world.controller != null and saved != null and _world.controller.intent_source == _neutral_intent:
		_world.controller.intent_source = saved


func _finish_segment() -> void:
	if _segment == null:
		return
	flight.release()
	_world.controller.options.visible = true
	view.lead = Vector2.ZERO
	_release_boss()
	var finished_segment := _segment
	var final_stats := stats()
	var resume_waves := _typing_run and _is_boss_segment(finished_segment) and not _world.finished
	_clear_carriers()
	if glyph_shots != null:
		glyph_shots.clear()
	if _shot_view != null:
		_shot_view.set_shots([])
	if ticker != null:
		ticker.bind(null)
		ticker.set_queue(PackedStringArray())
		ticker.set_banner("")
	if view != null and not resume_waves:
		view.exit()
	input.active = false
	input.drain()
	if not resume_waves:
		_world.player.position = _saved_position
		_world.ctx.player_pos = _saved_position
		if _saved_intent != null:
			_world.controller.intent_source = _saved_intent
	_state = State.IDLE
	EventBus.typing_segment_ended.emit(finished_segment.id, final_stats)
	_segment = null
	_combat_bridge.end()
	_clear_boss_runtime()
	_sync_ui_state()
	if resume_waves:
		var wave_segment := _make_type_run_segment()
		if wave_segment != null:
			_begin_segment(wave_segment)


## Training hook: starts `segment` now, outside the stage clock. False when a
## segment is already running or the world is not set up.
func begin_practice(segment: TypingSegmentDef) -> bool:
	if _world == null or _world.controller == null or segment == null or is_active():
		return false
	_configure_stage_if_needed()
	_begin_segment(segment)
	return true


## Training hook: ends the running segment early, as if its clock ran out.
func end_practice() -> void:
	if is_active():
		_finish_segment()
