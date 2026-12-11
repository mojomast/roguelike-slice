class_name RunController
extends Node
## Owns the run state machine and the fixed-tick loop. Talks to every other
## system only through EventBus.
##
## Command line (after `--`): --seed=N  --autoplay  --film

enum State { TITLE, INTRO, PLAYING, CLEARED, DYING, SHOP, ENDED }

const INTRO_TIME := 1.1
const DYING_TIME := 1.6
const CLEAR_DELAY := 0.9
const AUTOPLAY_PICK_DELAY := 1.4
const AUTOPLAY_RESTART_DELAY := 4.0

var state: State = State.TITLE
var run: RunState
var sim: RoundSim
var registry: ModifierRegistry
var autoplay := false
var film_mode := false

var _offer: Array[ModifierDef] = []
var _target := 0
var _time_limit := 0.0
var _time_left := 0.0
var _accum := 0.0
var _state_timer := 0.0
var _cli_seed := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure_actions()
	registry = ModifierRegistry.load_dir()
	_parse_cli()
	EventBus.start_requested.connect(start_run)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.restart_requested.connect(func() -> void: start_run(-1))
	_set_state(State.TITLE)
	if film_mode:
		EventBus.film_mode_changed.emit.call_deferred(true)
	if autoplay:
		_state_timer = 0.8


func _parse_cli() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_cli_seed = int(arg.get_slice("=", 1))
		elif arg == "--autoplay":
			autoplay = true
		elif arg == "--film":
			film_mode = true


static func random_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0 + Time.get_ticks_usec()) % 1000000


func start_run(run_seed: int = -1) -> void:
	if run_seed < 0:
		run_seed = _cli_seed if _cli_seed >= 0 else random_seed()
		_cli_seed = -1
	get_tree().paused = false
	run = RunState.new(run_seed)
	EventBus.run_started.emit(run_seed)
	EventBus.modifiers_changed.emit([])
	_start_round()


func _start_round() -> void:
	sim = run.build_round()
	_target = run.target_for(run.round_index)
	_time_limit = run.time_limit_for(run.round_index, sim.rules)
	_time_left = _time_limit
	_accum = 0.0
	EventBus.sim_created.emit(sim)
	EventBus.round_started.emit(run.round_index, RunState.TOTAL_ROUNDS, _target, _time_limit)
	EventBus.score_changed.emit(0, _target)
	EventBus.timer_changed.emit(_time_left, _time_limit)
	_set_state(State.INTRO, INTRO_TIME)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	match state:
		State.TITLE:
			if autoplay and _tick_timer(delta):
				start_run(-1)
		State.INTRO:
			if _tick_timer(delta):
				_set_state(State.PLAYING)
		State.PLAYING:
			_process_playing(delta)
		State.CLEARED:
			if _tick_timer(delta):
				if run.is_final_round():
					_end_run(true)
				else:
					_offer_upgrades()
		State.DYING:
			if _tick_timer(delta):
				_end_run(false)
		State.SHOP:
			if autoplay and _tick_timer(delta) and not _offer.is_empty():
				EventBus.upgrade_chosen.emit(_offer[0].id)
		State.ENDED:
			if autoplay and _tick_timer(delta):
				start_run(run.run_seed + 1)


func _process_playing(delta: float) -> void:
	_time_left = maxf(0.0, _time_left - delta)
	EventBus.timer_changed.emit(_time_left, _time_limit)
	_accum += delta
	while _accum >= sim.tick_dt and state == State.PLAYING:
		_accum -= sim.tick_dt
		if autoplay:
			sim.queue_turn(Autopilot.choose_dir(sim))
		var events := sim.step()
		_relay(events)
		EventBus.sim_stepped.emit(sim)
		_check_outcome()
	if state == State.PLAYING:
		_check_outcome()


func _check_outcome() -> void:
	match RunState.round_outcome(sim, _time_left, _target):
		RunState.Outcome.CLEARED:
			run.record_round(sim, true)
			EventBus.round_cleared.emit(run.round_index, sim.score)
			_set_state(State.CLEARED, CLEAR_DELAY)
		RunState.Outcome.FAILED:
			run.record_round(sim, false)
			var reason := sim.death_reason if not sim.alive else "time"
			EventBus.round_failed.emit(run.round_index, sim.score, _target, reason)
			_set_state(State.DYING, DYING_TIME)


func _offer_upgrades() -> void:
	_offer = run.roll_offer(registry)
	if _offer.is_empty():
		_next_round()
		return
	_set_state(State.SHOP, AUTOPLAY_PICK_DELAY)
	EventBus.upgrades_offered.emit(_offer)


func _on_upgrade_chosen(id: StringName) -> void:
	if state != State.SHOP:
		return
	for def in _offer:
		if def.id == id:
			run.add_modifier(def)
			break
	_offer = []
	EventBus.modifiers_changed.emit(run.modifiers.duplicate())
	_next_round()


func _next_round() -> void:
	run.advance()
	_start_round()


func _end_run(won: bool) -> void:
	if state == State.ENDED:
		return
	var names: Array[String] = []
	for def in run.modifiers:
		names.append(def.display_name)
	var stats := run.stats.duplicate()
	stats.merge({"seed": run.run_seed, "score": run.total_score, "round": run.round_index + 1,
		"total_rounds": RunState.TOTAL_ROUNDS, "modifiers": names,
		"reason": "" if won else (sim.death_reason if not sim.alive else "time")})
	_set_state(State.ENDED, AUTOPLAY_RESTART_DELAY)
	EventBus.run_ended.emit(won, stats)


func _set_state(s: State, timer: float = 0.0) -> void:
	state = s
	_state_timer = timer
	EventBus.state_changed.emit(State.keys()[s].to_lower())


func _tick_timer(delta: float) -> bool:
	_state_timer -= delta
	return _state_timer <= 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event.is_action_pressed("toggle_film_mode"):
		film_mode = not film_mode
		EventBus.film_mode_changed.emit(film_mode)
	elif event.is_action_pressed("pause") and state in [State.PLAYING, State.INTRO]:
		get_tree().paused = not get_tree().paused
		EventBus.pause_toggled.emit(get_tree().paused)
	elif state in [State.PLAYING, State.INTRO] and sim != null and not get_tree().paused:
		for action: String in InputSetup.MOVE_ACTIONS:
			if event.is_action_pressed(action):
				sim.queue_turn(InputSetup.MOVE_ACTIONS[action])
				get_viewport().set_input_as_handled()
				return


func _relay(events: Array[Dictionary]) -> void:
	for ev in events:
		match ev.type:
			"food_eaten":
				EventBus.food_eaten.emit(ev.cell, ev.chips, ev.mult, ev.points, ev.combo, ev.golden)
			"food_spawned":
				EventBus.food_spawned.emit(ev.cell, ev.golden)
			"snake_died":
				EventBus.snake_died.emit(ev.cell, ev.reason)
			"ghost_used":
				EventBus.ghost_used.emit(ev.cell)
			"tail_cut":
				EventBus.tail_cut.emit(ev.cell, ev.segments, ev.points)
			"enemy_killed":
				EventBus.enemy_killed.emit(ev.cell, ev.points)
			"explosion":
				EventBus.explosion.emit(ev.cell, ev.radius)
			"wall_shattered":
				EventBus.wall_shattered.emit(ev.cell)
	if not events.is_empty():
		EventBus.score_changed.emit(sim.score, _target)
