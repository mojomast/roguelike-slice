class_name RunController
extends Node
## Owns the run state machine: title -> sector -> draft -> sector ... -> end.
## Drives the GameWorld and talks to UI, audio and VFX only through EventBus.
##
## Levels (data/levels/*.tres) supply each sector's stage and look.
##
## Command line (after `--`): --seed=N  --autoplay  --film  --skin=<id>  --level=<id>

enum State { TITLE, PLAYING, DRAFT, ENDED }

const POWER_BAR_PATH := "res://data/power_bar/classic.tres"
const DRAFT_PICKER_PATH := "../UI/DraftPicker"
const AUTOPLAY_TITLE_DELAY := 1.0
const AUTOPLAY_PICK_DELAY := 2.2
const AUTOPLAY_RESTART_DELAY := 5.0

@export var world: GameWorld

var state: State = State.TITLE
var run: RunState
var registry: UpgradeRegistry
var level: LevelDef
var stage: StageDef
var power_layout: PowerBarDef
var autoplay := false
var film_mode := false

var _draft_picker: DraftPicker = null
var _offer: Array[UpgradeDef] = []
var _state_timer := 0.0
var _cli_seed := -1
var _start_level: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure_actions()
	registry = UpgradeRegistry.load_dir()
	power_layout = load(POWER_BAR_PATH)
	var cli := CliArgs.from_os()
	_cli_seed = cli.seed
	autoplay = cli.autoplay
	film_mode = cli.film
	_start_level = StringName(cli.level)
	if _start_level != &"" and LevelLibrary.by_id(_start_level) == null:
		push_warning("Unknown level '%s'" % _start_level)
		_start_level = &""
	_use_level(0)
	_draft_picker = get_node_or_null(DRAFT_PICKER_PATH) as DraftPicker
	if _draft_picker:
		_draft_picker.reroll_requested.connect(_on_draft_reroll)
		_draft_picker.skip_requested.connect(_on_draft_skip)
		_draft_picker.banish_requested.connect(_on_draft_banish)
	EventBus.start_requested.connect(start_run)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.restart_requested.connect(func() -> void: start_run(-1))
	world.sector_finished.connect(_on_sector_finished)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_set_state(State.TITLE, AUTOPLAY_TITLE_DELAY)
	if film_mode:
		EventBus.film_mode_changed.emit.call_deferred(true)


static func random_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0 + Time.get_ticks_usec()) % 1000000


func start_run(run_seed: int = -1) -> void:
	if run_seed < 0:
		run_seed = _cli_seed if _cli_seed >= 0 else random_seed()
		_cli_seed = -1
	get_tree().paused = false
	run = RunState.new(run_seed)
	world.setup_run(power_layout, run.rules(), run.start_lives(), _make_intent())
	EventBus.run_started.emit(run_seed)
	EventBus.upgrades_changed.emit([])
	_begin_sector()


func _make_intent() -> Variant:
	return Autopilot.new() if autoplay else HumanIntent.new()


## Activates the level for a sector (only when it changes, so re-skins and
## palette swaps happen at level boundaries).
func _use_level(sector: int) -> void:
	var next := LevelLibrary.for_sector(sector, _start_level)
	if next == null:
		push_error("No LevelDef in %s" % LevelLibrary.DIR)
		return
	stage = next.stage
	if next != level or LevelLibrary.current() != next:
		level = next
		LevelLibrary.activate(level)


func _begin_sector() -> void:
	_use_level(run.sector)
	world.begin_sector(stage, run.rules(), run.sector_rng(), run.sector, level.track if level else null)
	EventBus.sector_started.emit(run.sector, RunState.TOTAL_SECTORS, level.display_name if level else stage.display_name)
	_set_state(State.PLAYING)


func _on_sector_finished(won: bool) -> void:
	run.record_sector(world.stats, world.score.score, world.score.max_chain, won)
	if not won:
		_end_run(false)
		return
	EventBus.sector_cleared.emit(run.sector)
	if run.is_final_sector():
		_end_run(true)
		return
	_offer = run.roll_draft(registry)
	if _offer.is_empty():
		_next_sector()
		return
	if _draft_picker:
		_draft_picker.setup(registry, run._draft_rng, run.upgrade_ids)
	_set_state(State.DRAFT, AUTOPLAY_PICK_DELAY)
	EventBus.upgrades_offered.emit(_offer)


func _on_upgrade_chosen(id: StringName) -> void:
	if state != State.DRAFT:
		return
	var before := run.rules().i("extra_lives")
	for def in _offer:
		if def.id == id:
			run.add_upgrade(def)
			break
	_offer = []
	var gained := run.rules().i("extra_lives") - before
	if gained > 0:
		world.lives += gained
		EventBus.lives_changed.emit(world.lives)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_next_sector()


## The picker rerolls/banishes its own offer; mirror it so the next chosen id
## resolves against the cards actually on screen.
func _mirror_picker_offer() -> void:
	if _draft_picker == null:
		return
	_offer.clear()
	for card in _draft_picker.current_offer():
		if card is UpgradeDef:
			var def: UpgradeDef = card
			_offer.append(def)


func _on_draft_reroll() -> void:
	if state == State.DRAFT:
		_mirror_picker_offer()


func _on_draft_banish(_index: int) -> void:
	if state == State.DRAFT:
		_mirror_picker_offer()


## Skip is a real choice: spend shards on extra ships and move on without a
## card. Autoplay never calls the picker, so the bot still only ever picks.
func _on_draft_skip() -> void:
	if state != State.DRAFT or _draft_picker == null:
		return
	var ships := _draft_picker.shards_to_lives()
	if ships > 0:
		_draft_picker.shards -= ships * DraftPicker.SHARDS_PER_SHIP
		world.lives += ships
		EventBus.lives_changed.emit(world.lives)
	_offer = []
	_draft_picker.visible = false
	_next_sector()


func _next_sector() -> void:
	run.advance()
	_begin_sector()


## The bot's draft taste: weapon rewiring first (it films best), then rare.
static func autoplay_pick(offer: Array[UpgradeDef]) -> UpgradeDef:
	var best: UpgradeDef = null
	var best_score := -INF
	for def in offer:
		var s := float(def.rarity) + (10.0 if "weapon" in def.tags else 0.0) + (2.0 if "power" in def.tags else 0.0)
		if s > best_score:
			best_score = s
			best = def
	return best


func _end_run(won: bool) -> void:
	if state == State.ENDED:
		return
	var names: Array[String] = []
	for def in run.upgrades:
		names.append(def.display_name)
	var stats := run.stats.duplicate()
	stats.merge({"seed": run.run_seed, "score": run.score, "sector": run.sector + 1,
		"total_sectors": RunState.TOTAL_SECTORS, "upgrades": names})
	world.running = false
	_set_state(State.ENDED, AUTOPLAY_RESTART_DELAY)
	EventBus.run_ended.emit(won, stats)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	match state:
		State.TITLE:
			if autoplay and _tick_timer(delta):
				start_run(-1)
		State.DRAFT:
			if autoplay and _tick_timer(delta) and not _offer.is_empty():
				EventBus.upgrade_chosen.emit(autoplay_pick(_offer).id)
		State.ENDED:
			if autoplay and _tick_timer(delta):
				start_run(run.run_seed + 1)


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
	elif event.is_action_pressed("pause") and state == State.PLAYING:
		get_tree().paused = not get_tree().paused
		EventBus.pause_toggled.emit(get_tree().paused)
