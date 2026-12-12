class_name RunController
extends Node
## Owns the run state machine: title -> sector -> draft -> route -> sector ... -> end.
## Drives the GameWorld and talks to UI, audio and VFX only through EventBus.
##
## Levels (data/levels/*.tres) supply each sector's stage and look.
## Starting decks (data/power_bar/*.tres) supply the power bar layout (default: classic).
##
## Meta progression (docs/META.md): owns the Profile, applies the title's run
## options (Pew Pressure, Daily Run) on every start and retry, records
## discoveries and personal bests. Bot runs never write the profile.
##
## Command line (after `--`): --seed=N  --autoplay  --film  --skin=<id>  --level=<id>
##   --pressure=N  --daily

enum State { TITLE, PLAYING, DRAFT, ROUTE, ENDED }

const POWER_BAR_DIR := "res://data/power_bar"
const POWER_BAR_PATH := "res://data/power_bar/classic.tres"
const DEFAULT_DECK_ID := &"classic"
const DRAFT_PICKER_PATH := "../UI/DraftPicker"
const UI_LAYER_PATH := "../UI"
const SECTOR_MAP_SCENE := preload("res://src/ui/sector_map.tscn")
const AUTOPLAY_TITLE_DELAY := 1.0
const AUTOPLAY_PICK_DELAY := 2.2
const AUTOPLAY_ROUTE_DELAY := 1.4
const AUTOPLAY_RESTART_DELAY := 5.0

@export var world: GameWorld

var state: State = State.TITLE
var run: RunState
var registry: UpgradeRegistry
var level: LevelDef
var stage: StageDef
var power_layout: PowerBarDef
var starting_decks: Dictionary = {}
var selected_deck_id: StringName = DEFAULT_DECK_ID
var autoplay := false
var film_mode := false
## Route id -> ModifierDef for the current run, rolled once when the run starts.
var route_modifiers: Dictionary = {}
## Options for the next start and every retry (title -> run_options_changed).
var options := RunOptions.new()
var profile: Profile

var _draft_picker: DraftPicker = null
var _sector_map: SectorMap = null
var _offer: Array[UpgradeDef] = []
var _route_offer: Array[RunState.RouteNode] = []
var _state_timer := 0.0
var _cli_seed := -1
var _start_level: StringName = &""
var _run_discoveries: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure_actions()
	registry = UpgradeRegistry.load_dir()
	_load_starting_decks()
	var cli := CliArgs.from_os()
	_cli_seed = cli.seed
	autoplay = cli.autoplay
	film_mode = cli.film
	_start_level = StringName(cli.level)
	options = RunOptions.new(maxi(0, int(cli.pressure)), bool(cli.daily))
	profile = Profile.load_default()
	profile.read_only = autoplay
	if _start_level != &"" and LevelLibrary.by_id(_start_level) == null:
		push_warning("Unknown level '%s'" % _start_level)
		_start_level = &""
	_use_level(0)
	_draft_picker = get_node_or_null(DRAFT_PICKER_PATH) as DraftPicker
	if _draft_picker:
		_draft_picker.reroll_requested.connect(_on_draft_reroll)
		_draft_picker.skip_requested.connect(_on_draft_skip)
		_draft_picker.banish_requested.connect(_on_draft_banish)
	_ensure_sector_map()
	EventBus.start_requested.connect(start_run)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.route_chosen.connect(_on_route_chosen)
	EventBus.restart_requested.connect(func() -> void: start_run(-1))
	EventBus.run_options_changed.connect(_on_run_options_changed)
	EventBus.fusion_ignited.connect(_on_fusion_ignited)
	world.sector_finished.connect(_on_sector_finished)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_set_state(State.TITLE, AUTOPLAY_TITLE_DELAY)
	if film_mode:
		EventBus.film_mode_changed.emit.call_deferred(true)


func _load_starting_decks() -> void:
	starting_decks.clear()
	for res in ResourceDirectory.load_all(POWER_BAR_DIR):
		if res is PowerBarDef:
			var bar: PowerBarDef = res
			var id: StringName = bar.id
			if id == &"":
				id = StringName(bar.resource_path.get_file().get_basename())
			starting_decks[id] = bar
	if starting_decks.has(DEFAULT_DECK_ID):
		selected_deck_id = DEFAULT_DECK_ID
		power_layout = starting_decks[DEFAULT_DECK_ID] as PowerBarDef
	else:
		power_layout = load(POWER_BAR_PATH) as PowerBarDef
		selected_deck_id = DEFAULT_DECK_ID


func select_starting_deck(deck_id: StringName) -> bool:
	if not starting_decks.has(deck_id):
		return false
	selected_deck_id = deck_id
	power_layout = starting_decks[deck_id] as PowerBarDef
	return true


func _ensure_sector_map() -> void:
	var ui_layer := get_node_or_null(UI_LAYER_PATH)
	if ui_layer == null:
		return
	_sector_map = ui_layer.get_node_or_null("SectorMap") as SectorMap
	if _sector_map == null and SECTOR_MAP_SCENE != null:
		_sector_map = SECTOR_MAP_SCENE.instantiate() as SectorMap
		if _sector_map != null:
			_sector_map.name = "SectorMap"
			ui_layer.add_child(_sector_map)


static func random_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0 + Time.get_ticks_usec()) % 1000000


func start_run(run_seed: int = -1) -> void:
	if run_seed < 0:
		run_seed = _cli_seed if _cli_seed >= 0 else random_seed()
		_cli_seed = -1
	var date := RunOptions.today() if options.daily else ""
	if options.daily:
		run_seed = RunOptions.daily_seed(date)
	get_tree().paused = false
	run = RunState.new(run_seed, _start_level, selected_deck_id)
	run.set_pressure(options.effective_pressure())
	run.daily_date = date
	var gift: UpgradeDef = RunOptions.daily_gift(registry, date) if options.daily else null
	if gift != null:
		run.add_upgrade(gift)
	_run_discoveries.clear()
	_offer = []
	_route_offer = []
	route_modifiers = ModifierDef.assign_to_map(run.sector_map, run.run_seed)
	world.setup_run(power_layout, run.rules(), run.start_lives(), _make_intent())
	EventBus.run_started.emit(run_seed)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_begin_sector()


func _make_intent() -> Variant:
	return Autopilot.new() if autoplay else HumanIntent.new()


## Activates the level for a sector (only when it changes, so re-skins and
## palette swaps happen at level boundaries).
func _use_level(sector: int) -> void:
	var desired_id := run.current_level_id() if run != null else &""
	var next: LevelDef = LevelLibrary.by_id(desired_id) if desired_id != &"" else null
	if next == null:
		next = LevelLibrary.for_sector(sector, _start_level)
	if next == null:
		push_error("No LevelDef in %s" % LevelLibrary.DIR)
		return
	stage = next.stage
	if next != level or LevelLibrary.current() != next:
		level = next
		LevelLibrary.activate(level)


func _current_modifier() -> ModifierDef:
	return ModifierDef.of_route(run.current_route) if run != null else null


## Sector rules are run.rules() plus the chosen route's modifier for this sector
## only. The patch is rebuilt every call and never written back to the run.
static func rules_with_modifier(base: RuleSet, modifier: ModifierDef) -> RuleSet:
	if modifier == null or modifier.effects.is_empty():
		return base
	var patched := RuleSet.new()
	patched.values = base.values.duplicate()
	var patch := UpgradeDef.new()
	patch.id = modifier.id
	patch.effects = modifier.effects
	patched.apply(patch)
	return patched


func _begin_sector() -> void:
	_use_level(run.sector)
	var sector_rules := rules_with_modifier(run.rules(), _current_modifier())
	world.begin_sector(stage, sector_rules, run.sector_rng(), run.sector_rank(), level.track if level else null)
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
		_offer_routes()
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
	_offer_routes()


func _offer_routes() -> void:
	_route_offer = run.offered_routes()
	if _route_offer.is_empty():
		_next_sector()
		return
	if _sector_map != null:
		var cur_id := run.current_route.id if run.current_route != null else &""
		_sector_map.setup(run.sector_map, cur_id, run.visited_route_ids)
	_set_state(State.ROUTE, AUTOPLAY_ROUTE_DELAY)
	EventBus.route_offered.emit(_route_offer)


func _on_route_chosen(route_id: StringName) -> void:
	if state != State.ROUTE:
		return
	var chosen := run.choose_route(route_id)
	if chosen == null and not _route_offer.is_empty():
		run.choose_route(_route_offer[0].id)
	_route_offer = []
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
	var routes := run.offered_routes()
	if not routes.is_empty():
		run.choose_route(routes[0].id)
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


## Autoplay always takes the first offered route.
static func autoplay_pick_route(offer: Array[RunState.RouteNode]) -> RunState.RouteNode:
	return offer[0] if not offer.is_empty() else null


func _end_run(won: bool) -> void:
	if state == State.ENDED:
		return
	var names: Array[String] = []
	for def in run.upgrades:
		names.append(def.display_name)
	var stats := run.stats.duplicate()
	var mode := run.mode()
	var is_best := _record_run(won)
	stats.merge({"seed": run.run_seed, "score": run.score, "sector": run.sector + 1,
		"total_sectors": RunState.TOTAL_SECTORS, "upgrades": names, "mode": mode,
		"mode_label": RunOptions.mode_label(run.pressure, run.is_daily(), run.daily_date),
		"new_best": is_best, "discovered": _run_discoveries.duplicate()})
	world.running = false
	_set_state(State.ENDED, AUTOPLAY_RESTART_DELAY)
	EventBus.run_ended.emit(won, stats)
	if is_best:
		EventBus.new_best.emit(run.score, mode)


## Folds the run into the profile. Bot runs leave it untouched.
func _record_run(won: bool) -> bool:
	if autoplay or profile == null:
		return false
	var is_best := profile.record_run(run.mode(), run.score, won, run.pressure, run.daily_date)
	profile.save()
	return is_best


func _on_run_options_changed(pressure: int, daily: bool) -> void:
	options = RunOptions.new(pressure, daily)


func _on_fusion_ignited(recipe_id: StringName, _position: Vector2) -> void:
	if autoplay or profile == null or state != State.PLAYING:
		return
	profile.fusions_ignited += 1
	if profile.discover(recipe_id):
		var recipe := FusionLibrary.recipe(recipe_id)
		_run_discoveries.append(recipe.display_name if recipe != null else String(recipe_id))
		profile.save()
		EventBus.fusion_discovered.emit(recipe_id)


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
		State.ROUTE:
			if autoplay and _tick_timer(delta) and not _route_offer.is_empty():
				EventBus.route_chosen.emit(autoplay_pick_route(_route_offer).id)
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
