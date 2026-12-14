class_name RunController
extends Node
## Owns the run state machine: title -> sector -> draft -> route -> sector ... -> end.
## Drives the GameWorld and talks to UI, audio and VFX only through EventBus.
##
## Levels (data/levels/*.tres) supply each sector's stage and look.
## Starting decks (data/power_bar/*.tres) supply the power bar layout (default: classic).
##
## Meta progression (docs/META.md): owns the Profile, applies the title's run
## options (Pew Pressure, Daily Run, Type Pew) on every start and retry, records
## discoveries and personal bests. Bot runs never write the profile.
##
## Command line (after `--`): --seed=N  --autoplay  --film  --skin=<id>  --level=<id>
##   --pressure=N  --daily  --typepew

enum State { TITLE, PLAYING, DRAFT, ROUTE, ENDED }

const POWER_BAR_DIR := "res://data/power_bar"
const TYPING_CARD_DIR := "res://data/typing/cards"
const POWER_BAR_PATH := "res://data/power_bar/classic.tres"
const DEFAULT_DECK_ID := &"classic"
const DRAFT_PICKER_PATH := "../UI/DraftPicker"
const UI_LAYER_PATH := "../UI"
const SECTOR_MAP_SCENE := preload("res://src/ui/sector_map.tscn")
## Finished-run log. Under GUT this scratch path keeps the player's history
## untouched; tests override `history_path` with their own temp file.
const HISTORY_TEST_PATH := "user://run_history_under_test.json"
const META_PANEL := preload("res://src/ui/run_meta_panel.gd")
const ENDLESS_GRUNT := preload("res://data/enemies/dart.tres")
const AUTOPLAY_TITLE_DELAY := 1.0
const AUTOPLAY_PICK_DELAY := 2.2
const AUTOPLAY_ROUTE_DELAY := 1.4
const AUTOPLAY_RESTART_DELAY := 5.0

@export var world: GameWorld

var state: State = State.TITLE
var run: RunState
var registry: UpgradeRegistry
var typing_registry: UpgradeRegistry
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
## Where finished runs are logged for the end screen. Tests point this at a
## temp file so the player's log is never touched.
var history_path: String = _initial_history_path()
## Captured at run start; the title controls may change while a run is live.
var run_typing := false
var run_typing_difficulty := 0
## --endless forces endless after the last sector. Human runs enter it anyway.
var want_endless := false
## Shop, boons, relics, scrap, loot and endless for the live run.
var meta: RunMeta

var _draft_picker: DraftPicker = null
var _sector_map: SectorMap = null
var _meta_panel: RunMetaPanel = null
var _meta_open := false
var _offer: Array[UpgradeDef] = []
var _route_offer: Array[RunState.RouteNode] = []
var _state_timer := 0.0
var _cli_seed := -1
var _start_level: StringName = &""
var _run_discoveries: Array[String] = []
## Meta shell: continue a saved run, or play an input tape back.
var resume_state: RunState = null
var replay_recording: InputRecording = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure_actions()
	registry = UpgradeRegistry.load_dir()
	_load_starting_decks()
	var cli := CliArgs.from_os()
	_cli_seed = cli.seed
	autoplay = cli.autoplay
	film_mode = cli.film
	_start_level = RunFlowHelpers.valid_start_level(cli.level)
	options = RunOptions.new(maxi(0, int(cli.pressure)), bool(cli.daily), bool(cli.typepew))
	want_endless = bool(cli.get("endless", false))
	profile = Profile.load_default()
	profile.read_only = autoplay
	_use_level(0)
	_draft_picker = get_node_or_null(DRAFT_PICKER_PATH) as DraftPicker
	if _draft_picker:
		_draft_picker.reroll_requested.connect(_on_draft_reroll)
		_draft_picker.skip_requested.connect(_on_draft_skip)
		_draft_picker.banish_requested.connect(_on_draft_banish)
	_ensure_sector_map()
	_ensure_meta_panel()
	EventBus.start_requested.connect(start_run)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.route_chosen.connect(_on_route_chosen)
	EventBus.restart_requested.connect(func() -> void: start_run(-1))
	EventBus.run_options_changed.connect(_on_run_options_changed)
	_ensure_type_pew_signal()
	EventBus.fusion_ignited.connect(_on_fusion_ignited)
	world.sector_finished.connect(_on_sector_finished)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_set_state(State.TITLE, AUTOPLAY_TITLE_DELAY)
	if film_mode:
		EventBus.film_mode_changed.emit.call_deferred(true)


func _load_starting_decks() -> void:
	power_layout = RunFlowHelpers.load_starting_decks(starting_decks, POWER_BAR_DIR, POWER_BAR_PATH, DEFAULT_DECK_ID)
	selected_deck_id = DEFAULT_DECK_ID


func select_starting_deck(deck_id: StringName) -> bool:
	if not starting_decks.has(deck_id):
		return false
	selected_deck_id = deck_id
	power_layout = starting_decks[deck_id] as PowerBarDef
	return true


## The shell's meta group, or null when the title has not spawned it yet.
## Headless tests that start a run in the same frame as main.tscn stay on the
## vanilla path because the shell is added on the next idle frame.
func _live_group() -> MetaGroup:
	var ui := get_node_or_null(UI_LAYER_PATH)
	if ui == null:
		return null
	var shell := ui.get_node_or_null("MetaShell") as MetaShell
	if shell == null:
		return null
	return shell.group


## Resets to the classic deck, then applies the selected preset's ship.
## Returns the validated loadout, or {} when nothing is selected.
func _apply_loadout_deck() -> Dictionary:
	var group := _live_group()
	if group == null:
		return {}
	select_starting_deck(DEFAULT_DECK_ID)
	var loadout := group.applied(WeaponLibrary.ids(), _modifier_ids())
	if not bool(loadout.get("found", false)):
		return {}
	_select_loadout_ship(StringName(String(loadout.get("ship", &"standard"))))
	return loadout


func _select_loadout_ship(ship: StringName) -> void:
	if ship == &"" or ship == &"standard" or ship == &"classic":
		select_starting_deck(DEFAULT_DECK_ID)
		return
	if select_starting_deck(ship):
		return
	SkinLibrary.select(String(ship))


func _modifier_ids() -> Array:
	var ids: Array = []
	for def in ModifierDef.load_all():
		ids.append(def.id)
	return ids


## Fresh balancer and ghost for this run. Safe when the shell is absent.
func _arm_meta(seed: int) -> void:
	var group := _live_group()
	if group == null or meta == null or world == null:
		return
	group.begin_run(seed)
	meta.shaper = group
	group.attach_ghost(world)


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
	return RunFlowHelpers.random_seed()


static func _initial_history_path() -> String:
	for arg in OS.get_cmdline_args():
		if arg.ends_with("gut_cmdln.gd"):
			return HISTORY_TEST_PATH
	return RunHistory.DEFAULT_PATH


func start_run(run_seed: int = -1) -> void:
	if resume_state != null:
		var resumed := resume_state
		resume_state = null
		_start_resumed(resumed)
		return
	var daily := options.is_daily()
	var resolved := RunFlowHelpers.resolve_run_seed(run_seed, _cli_seed, daily)
	run_seed = int(resolved["seed"])
	_cli_seed = int(resolved["cli_seed"])
	var date := String(resolved["date"])
	get_tree().paused = false
	run_typing = options.typing
	run_typing_difficulty = Settings.instance().typing_difficulty
	var loadout := _apply_loadout_deck()
	run = RunFlowHelpers.create_run(run_seed, _start_level, selected_deck_id,
		options.effective_pressure(), daily, date, registry)
	var group := _live_group()
	if group != null and bool(loadout.get("found", false)):
		group.grant_rules(run, loadout)
	_run_discoveries.clear()
	_offer = []
	_route_offer = []
	_meta_open = false
	meta = RunMeta.new()
	meta.begin(run, profile, _draft_registry())
	if not EventBus.enemy_destroyed.is_connected(_on_loot_kill):
		EventBus.enemy_destroyed.connect(_on_loot_kill)
	route_modifiers = ModifierDef.assign_to_map(run.sector_map, run.run_seed)
	world.setup_run(power_layout, run.rules(), run.start_lives(), _make_intent(), run_typing)
	_set_typing_modal(false)
	if group != null and bool(loadout.get("found", false)):
		group.grant_options(world, loadout)
	_arm_meta(run.run_seed)
	EventBus.run_started.emit(run_seed)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_begin_sector()


func _make_intent() -> Variant:
	if autoplay:
		return Autopilot.new()
	if replay_recording != null:
		var replay := ReplayIntent.new(replay_recording)
		replay_recording = null
		return replay
	var human := HumanIntent.new()
	human.follow_settings = true
	human.auto_fire = Settings.instance().auto_fire
	return human


## Continues a snapshot the meta shell loaded. The sector starts over; score,
## upgrades and the route come back with the player.
func _start_resumed(resumed: RunState) -> void:
	get_tree().paused = false
	run_typing = options.typing
	run_typing_difficulty = Settings.instance().typing_difficulty
	run = resumed
	_run_discoveries.clear()
	_offer = []
	_route_offer = []
	_meta_open = false
	meta = RunMeta.new()
	meta.begin(run, profile, _draft_registry())
	if not EventBus.enemy_destroyed.is_connected(_on_loot_kill):
		EventBus.enemy_destroyed.connect(_on_loot_kill)
	route_modifiers = ModifierDef.assign_to_map(run.sector_map, run.run_seed)
	world.setup_run(power_layout, run.rules(), run.start_lives(), _make_intent(), run_typing)
	_set_typing_modal(false)
	_arm_meta(run.run_seed)
	world.score.score = run.score
	world.score.max_chain = int(run.stats.get("max_chain", 0))
	for key in ["kills", "grazes", "deaths", "capsules"]:
		world.stats[key] = int(run.stats.get(key, 0))
	EventBus.run_started.emit(run.run_seed)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_begin_sector()


## Pause → Quit. The snapshot, if the shell saved one, is what Continue loads.
func return_to_title() -> void:
	get_tree().paused = false
	if world != null:
		world.running = false
	_offer.clear()
	_route_offer.clear()
	_set_state(State.TITLE)


## Activates the level for a sector (only when it changes, so re-skins and
## palette swaps happen at level boundaries).
func _use_level(sector: int) -> void:
	var next := RunFlowHelpers.level_for_sector(run, sector, _start_level)
	if next == null:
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
	return RunFlowHelpers.rules_with_modifier(base, modifier)


func _begin_sector() -> void:
	if world.backdrop != null:
		world.backdrop.ambient_seed = run.run_seed
	_use_level(run.sector)
	var sector_rules := rules_with_modifier(run.rules(), _current_modifier())
	if meta != null:
		sector_rules = meta.apply_relics(sector_rules)
	world.hold_victory = false
	world.step_hook = Callable()
	world.begin_sector(stage, sector_rules, run.sector_rng(), run.sector_rank(), level.track if level else null, run.sector)
	_set_state(State.PLAYING)
	EventBus.sector_started.emit(run.sector, RunState.TOTAL_SECTORS, level.display_name if level else stage.display_name)
	if _meta_panel != null and meta != null:
		_meta_panel.show_wallet(meta)


func _on_sector_finished(won: bool) -> void:
	var fled := world.boss_fled
	world.boss_fled = false
	if meta != null and meta.endless_active:
		if not won:
			_end_run(meta.campaign_cleared)
		return
	# The final boss has to be killed. Warping out clears nothing, pays no
	# boss rewards, and must not open endless.
	if won and fled and run.is_final_sector():
		won = false
	run.record_sector(world.stats, world.score.score, world.score.max_chain, won)
	if won and meta != null:
		meta.on_sector_cleared(run.sector)
	if not won:
		_end_run(false)
		return
	EventBus.sector_cleared.emit(run.sector)
	if run.is_final_sector():
		if _continue_endless():
			_enter_endless()
		else:
			_end_run(true)
		return
	var draft_registry := _draft_registry()
	_offer = run.roll_draft(draft_registry)
	var group := _live_group()
	if group != null and not _offer.is_empty():
		var salt := SeededRng.derive(run.run_seed, "draft-balance:%d" % run.sector)
		var shaped: Array = group.balance_offer(draft_registry, run.upgrade_ids, salt, _offer)
		var next: Array[UpgradeDef] = []
		for item in shaped:
			if item is UpgradeDef:
				next.append(item as UpgradeDef)
		if not next.is_empty():
			_offer = next
	if _offer.is_empty():
		_offer_routes()
		return
	if _draft_picker:
		_draft_picker.setup(draft_registry, run._draft_rng, run.upgrade_ids)
	_set_state(State.DRAFT, AUTOPLAY_PICK_DELAY)
	EventBus.upgrades_offered.emit(_offer)


func _on_upgrade_chosen(id: StringName) -> void:
	if state != State.DRAFT:
		return
	var gained := RunFlowHelpers.apply_upgrade_choice(run, _offer, id)
	_offer = []
	if gained > 0:
		world.lives += gained
		EventBus.lives_changed.emit(world.lives)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_offer_routes()


func _offer_routes() -> void:
	_route_offer = run.offered_routes()
	if _route_offer.is_empty():
		_arrive(-1)
		return
	if meta != null:
		meta.annotate(_route_offer)
	if _sector_map != null:
		var cur_id := run.current_route.id if run.current_route != null else &""
		_sector_map.setup(run.sector_map, cur_id, run.visited_route_ids)
	_set_state(State.ROUTE, AUTOPLAY_ROUTE_DELAY)
	EventBus.route_offered.emit(_route_offer)


func _on_route_chosen(route_id: StringName) -> void:
	if state != State.ROUTE:
		return
	var index := 0
	for i in _route_offer.size():
		if _route_offer[i].id == route_id:
			index = i
			break
	RunFlowHelpers.choose_route_or_first(run, route_id, _route_offer)
	_route_offer = []
	_arrive(index)


## The picker rerolls/banishes its own offer; mirror it so the next chosen id
## resolves against the cards actually on screen.
func _mirror_picker_offer() -> void:
	if _draft_picker == null:
		return
	RunFlowHelpers.copy_upgrade_defs_from(_draft_picker.current_offer(), _offer)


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
	var ships := RunFlowHelpers.spend_skip_shards(_draft_picker)
	if ships > 0:
		world.lives += ships
		EventBus.lives_changed.emit(world.lives)
	_offer = []
	_draft_picker.visible = false
	RunFlowHelpers.choose_first_offered_route(run)
	_arrive(0)


## Advances into the next sector. Shop, elite, boon and rest stops open a
## prompt for a human; autoplay resolves them and keeps flying.
func _arrive(route_index: int) -> void:
	var kind := SectorGraph.COMBAT
	if meta != null:
		kind = meta.commit(route_index)
	run.advance()
	_set_state(State.PLAYING)
	if meta != null and meta.needs_prompt(kind) and not autoplay:
		_open_prompt(kind)
		return
	if meta != null and meta.needs_prompt(kind):
		meta.resolve(kind, world)
	_begin_sector()


## Gates the typing overlay and keyboard while a shop, boon or results panel
## owns input. Non-typing worlds have no director, so this is a no-op there.
func _set_typing_modal(open: bool) -> void:
	if world == null or world.typing == null:
		return
	world.typing.set_modal_open(open)


func _open_prompt(kind: StringName) -> void:
	if meta == null or _meta_panel == null:
		if meta != null and meta.endless_active:
			world.running = true
			return
		_begin_sector()
		return
	var which := meta.present(kind, world)
	_meta_open = true
	world.running = false
	_set_typing_modal(true)
	_meta_panel.show_prompt(meta, which)


func _close_prompt() -> void:
	_meta_open = false
	_set_typing_modal(false)
	if _meta_panel != null:
		_meta_panel.close_prompt()
	if meta != null and meta.endless_active:
		world.running = true
		if _meta_panel != null:
			_meta_panel.show_wallet(meta)
		return
	_begin_sector()


func _on_meta_pick(index: int) -> void:
	if not _meta_open or meta == null:
		return
	if meta.prompt == "shop":
		meta.buy(index, world)
	else:
		meta.pick_boon(index)
	_meta_panel.refresh(meta)


func _on_meta_reroll() -> void:
	if not _meta_open or meta == null:
		return
	meta.reroll_prompt()
	_meta_panel.refresh(meta)


func _on_meta_continue() -> void:
	if not _meta_open or meta == null:
		return
	if meta.prompt == "shop":
		meta.close_shop()
	elif meta.prompt == "boon":
		meta.skip_boon()
	_close_prompt()


func _on_loot_kill(_enemy_id: StringName, _at: Vector2, _points: int) -> void:
	if meta == null or state != State.PLAYING or _meta_open:
		return
	meta.on_kill()
	if _meta_panel != null:
		_meta_panel.show_wallet(meta)


func _continue_endless() -> bool:
	return want_endless or not autoplay


func _enter_endless() -> void:
	var grunt: EnemyDef = ENDLESS_GRUNT
	var boss_def: BossDef = null
	if stage != null:
		boss_def = stage.boss
		if not stage.waves.is_empty() and stage.waves[0] != null and stage.waves[0].enemy != null:
			grunt = stage.waves[0].enemy
	meta.start_endless(grunt, boss_def)
	var quiet := StageDef.new()
	quiet.id = &"endless"
	quiet.display_name = "Endless"
	quiet.duration = 3600.0
	quiet.boss_warning_time = 99.0
	quiet.scroll_speed = stage.scroll_speed if stage != null else 90.0
	if stage != null:
		quiet.layer_speeds = stage.layer_speeds.duplicate()
		quiet.layer_tints = stage.layer_tints.duplicate()
		quiet.ambient = stage.ambient
	var sector_rules := run.rules()
	if meta != null:
		sector_rules = meta.apply_relics(sector_rules)
	world.hold_victory = true
	world.begin_sector(quiet, sector_rules, run.sector_rng(), run.sector_rank(), null, run.sector)
	world.step_hook = Callable(self, "_on_endless_tick")
	_set_state(State.PLAYING)
	EventBus.sector_started.emit(run.sector, RunState.TOTAL_SECTORS, "Endless")
	if _meta_panel != null:
		_meta_panel.show_wallet(meta)


func _on_endless_tick(dt: float, enemies_alive: int) -> void:
	if meta == null or not meta.endless_active:
		return
	meta.on_endless_tick(world, dt, enemies_alive)
	if not meta.shop_waiting:
		return
	meta.shop_waiting = false
	if autoplay:
		meta.resolve(SectorGraph.SHOP, world)
		return
	world.running = false
	_open_prompt(SectorGraph.SHOP)


func _ensure_meta_panel() -> void:
	var ui_layer := get_node_or_null(UI_LAYER_PATH)
	if ui_layer == null:
		return
	_meta_panel = ui_layer.get_node_or_null("RunMetaPanel") as RunMetaPanel
	if _meta_panel == null:
		_meta_panel = META_PANEL.new()
		_meta_panel.name = "RunMetaPanel"
		ui_layer.add_child(_meta_panel)
	if not _meta_panel.picked.is_connected(_on_meta_pick):
		_meta_panel.picked.connect(_on_meta_pick)
		_meta_panel.rerolled.connect(_on_meta_reroll)
		_meta_panel.continued.connect(_on_meta_continue)


## The bot's draft taste: weapon rewiring first (it films best), then rare.
static func autoplay_pick(offer: Array[UpgradeDef]) -> UpgradeDef:
	return RunFlowHelpers.autoplay_pick(offer)


## Autoplay always takes the first offered route.
static func autoplay_pick_route(offer: Array[RunState.RouteNode]) -> RunState.RouteNode:
	return RunFlowHelpers.autoplay_pick_route(offer)


func _end_run(won: bool) -> void:
	if state == State.ENDED:
		return
	world.step_hook = Callable()
	world.hold_victory = false
	world.running = false
	_set_typing_modal(true)
	_meta_open = false
	if _meta_panel != null:
		_meta_panel.close_prompt()
		_meta_panel.hide_wallet()
	var mode := _run_mode()
	var is_best := _record_run(won)
	if meta != null and not autoplay:
		meta.finish_unlocks(profile)
	var stats := RunFlowHelpers.end_run_stats(run, mode, is_best, _run_discoveries)
	if meta != null:
		meta.stamp_stats(stats)
	stats["mode_label"] = RunOptions.mode_label(run.pressure, run.is_daily(), run.daily_date, run_typing)
	_append_history(won, stats, _now_unix())
	world.running = false
	_set_state(State.ENDED, AUTOPLAY_RESTART_DELAY)
	EventBus.run_ended.emit(won, stats)
	if is_best:
		var group := _live_group()
		if group != null:
			group.keep_best()
		EventBus.new_best.emit(run.score, mode)


func _run_mode() -> String:
	if run_typing:
		return Profile.typing_mode_key(run_typing_difficulty)
	return run.mode()


func _draft_registry() -> UpgradeRegistry:
	if not run_typing:
		return registry
	if typing_registry == null:
		typing_registry = UpgradeRegistry.load_dir(TYPING_CARD_DIR)
	return typing_registry


## Folds the run into the profile. Bot runs leave it untouched.
func _record_run(won: bool) -> bool:
	if autoplay or profile == null:
		return false
	var is_best := profile.record_run(_run_mode(), run.score, won, run.pressure, run.daily_date)
	profile.save()
	return is_best


## Appends the finished run to the on-disk history. Read-only profiles (bot
## runs and test runs) never write. `at_unix` comes from the caller so tests
## can pin the clock.
func _append_history(won: bool, stats: Dictionary, at_unix: int) -> void:
	if profile == null or profile.read_only or run == null:
		return
	var history := RunHistory.new()
	history.load(history_path)
	history.add({
		"score": int(stats.get("score", run.score)),
		"mode": String(stats.get("mode", _run_mode())),
		"seed": int(stats.get("seed", run.run_seed)),
		"sector_reached": int(stats.get("sector", run.sector + 1)),
		"duration_s": float(stats.get("duration_s", 0.0)),
		"won": won,
		"lives_lost": int(stats.get("lives_lost", stats.get("deaths", 0))),
		"at_unix": at_unix,
	})
	history.save(history_path)


static func _now_unix() -> int:
	return int(Time.get_unix_time_from_system())


func _on_run_options_changed(pressure: int, daily: bool) -> void:
	options = RunOptions.new(pressure, daily, options.typing)


func _ensure_type_pew_signal() -> void:
	if not EventBus.has_user_signal(RunOptions.TYPE_PEW_OPTIONS_SIGNAL):
		EventBus.add_user_signal(RunOptions.TYPE_PEW_OPTIONS_SIGNAL, [{"name": "enabled", "type": TYPE_BOOL}])
	var callback := Callable(self, "_on_type_pew_options_changed")
	if not EventBus.is_connected(RunOptions.TYPE_PEW_OPTIONS_SIGNAL, callback):
		EventBus.connect(RunOptions.TYPE_PEW_OPTIONS_SIGNAL, callback)


func _on_type_pew_options_changed(enabled: bool) -> void:
	options = RunOptions.new(options.pressure, false if enabled else options.daily, enabled)


func _on_fusion_ignited(recipe_id: StringName, _position: Vector2) -> void:
	if autoplay or state != State.PLAYING:
		return
	var discovery := RunFlowHelpers.record_fusion_discovery(profile, recipe_id)
	if not discovery.discovered:
		return
	_run_discoveries.append(discovery.display_name)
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
