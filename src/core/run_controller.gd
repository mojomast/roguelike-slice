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

enum State { TITLE, PLAYING, DRAFT, ROUTE, ENDED, CONTINUE, BONUS }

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
const ARCADE_PANEL := preload("res://src/ui/run_arcade_panel.gd")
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
## `--swap-demo`: dress both guns, swap once mid-fight, then quit.
var swap_demo := false
var _swap_demo_left := -1.0
var _swap_demo_fired := false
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
## DifficultyLevel captured at run start. NORMAL until a run begins, so a
## world that never starts keeps the identity multipliers.
var run_difficulty: int = DifficultyLevel.Id.NORMAL
## --endless forces endless after the last sector. Human runs enter it anyway.
var want_endless := false
## Title TRAINING sets this. The next start_run opens the training sandbox.
var tutorial_pending := false
## Lesson ids for the next training. Empty runs the whole course.
var tutorial_lessons := PackedStringArray()
var tutorial: TutorialRange
## True from a training start until the next real run or the title. The
## sandbox never writes the real run's snapshot, history or profile score.
var training_session := false
var weapon_lab: WeaponLabSession
var weapon_access: WeaponAccessFlow
var _lab_deck: StringName = DEFAULT_DECK_ID
var practice: BossPractice
var _volleys := 0
var _cancels := 0
## `--training-demo`: a scripted pilot plays every lesson, then the app quits.
var training_demo := false
var _training_seed := -1
var _training_then_play := false
## Shop, boons, relics, scrap, loot and endless for the live run.
var meta: RunMeta
## Continues, score extends, the bonus rush and side objectives for the live run.
var arcade: RunArcade

var _draft_picker: DraftPicker = null
var _sector_map: SectorMap = null
var _meta_panel: RunMetaPanel = null
var _arcade_panel: RunArcadePanel = null
var _meta_open := false
var _offer: Array[UpgradeDef] = []
var _route_offer: Array[RunState.RouteNode] = []
var _state_timer := 0.0
var _cli_seed := -1
var _start_level: StringName = &""
## Region armed by the title. 1 is a normal campaign. Retry keeps the last value.
var _campaign_start := 1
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
	swap_demo = bool(cli.get("swap_demo", false))
	_start_level = RunFlowHelpers.valid_start_level(cli.level)
	options = RunOptions.new(maxi(0, int(cli.pressure)), bool(cli.daily), bool(cli.typepew))
	want_endless = bool(cli.get("endless", false))
	profile = Profile.load_default()
	profile.read_only = autoplay
	_read_training_cli()
	_use_level(0)
	_draft_picker = get_node_or_null(DRAFT_PICKER_PATH) as DraftPicker
	if _draft_picker:
		_draft_picker.reroll_requested.connect(_on_draft_reroll)
		_draft_picker.skip_requested.connect(_on_draft_skip)
		_draft_picker.banish_requested.connect(_on_draft_banish)
	_ensure_sector_map()
	_ensure_meta_panel()
	_ensure_arcade_panel()
	_ensure_arcade_hooks()
	weapon_access = WeaponAccessFlow.new()
	add_child(weapon_access)
	weapon_access.setup(get_node(UI_LAYER_PATH), registry)
	EventBus.start_requested.connect(start_run)
	EventBus.boss_spawned.connect(_remember_boss)
	EventBus.player_fired.connect(_count_volley)
	EventBus.bullets_cancelled.connect(_count_cancels)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.route_chosen.connect(_on_route_chosen)
	EventBus.restart_requested.connect(_on_restart_requested)
	EventBus.run_options_changed.connect(_on_run_options_changed)
	_ensure_type_pew_signal()
	EventBus.fusion_ignited.connect(_on_fusion_ignited)
	EventBus.weapon_swap_requested.connect(_on_weapon_swap_requested)
	EventBus.weapon_lab_requested.connect(start_weapon_lab)
	EventBus.weapon_lab_edit_requested.connect(edit_weapon_lab)
	EventBus.power_activated.connect(_on_equipment_purchase)
	EventBus.power_bar_changed.connect(_on_weapon_levels_changed)
	EventBus.weave_changed.connect(_on_weave_changed)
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


## A human who left the title on the blank preset starts on the seed's ship.
## An explicit L-cycle wins, and the bot stays on the classic deck.
func _apply_seeded_loadout(run_seed: int, loadout: Dictionary) -> void:
	if autoplay or not loadout.is_empty():
		return
	var group := _live_group()
	if group == null or group.selected != "":
		return
	_select_loadout_ship(RunVariety.starting_loadout(run_seed))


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
	if world != null:
		world.scrap_handler = _bank_size_scrap
	var group := _live_group()
	if group == null or meta == null or world == null:
		return
	group.begin_run(seed)
	meta.shaper = group
	group.attach_ghost(world)


## Scrap a brute, elite or giant kill pays (GameWorld.scrap_handler).
func _bank_size_scrap(amount: int, reason: String) -> void:
	if meta != null and meta.scrap != null:
		meta.scrap.earn(amount, reason)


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
	weapon_access.cancel()
	_leave_weapon_lab()
	_leave_practice()
	_volleys = 0
	_cancels = 0
	var training := tutorial_pending and not autoplay and resume_state == null
	tutorial_pending = false
	_disarm_tutorial()
	if training:
		_start_training(run_seed)
		return
	training_session = false
	if resume_state != null:
		var resumed := resume_state
		resume_state = null
		StageCampaign.disarm()
		_start_resumed(resumed)
		_campaign_start = run.campaign_start if run != null else 1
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
	_apply_seeded_loadout(run_seed, loadout)
	var campaign_start := StageCampaign.take_pending(_campaign_start)
	_campaign_start = campaign_start
	run = RunFlowHelpers.create_run(run_seed, _start_level, selected_deck_id,
		options.effective_pressure(), daily, date, registry, campaign_start)
	var group := _live_group()
	if group != null and bool(loadout.get("found", false)):
		group.grant_rules(run, loadout)
	_run_discoveries.clear()
	_offer = []
	_route_offer = []
	_meta_open = false
	meta = RunMeta.new()
	meta.begin(run, profile, _draft_registry())
	arcade = RunArcade.new()
	arcade.begin_run()
	if not EventBus.enemy_destroyed.is_connected(_on_loot_kill):
		EventBus.enemy_destroyed.connect(_on_loot_kill)
	route_modifiers = ModifierDef.assign_to_map(run.sector_map, run.run_seed)
	_capture_difficulty()
	world.setup_run(power_layout, run.rules(), _starting_lives(), _make_intent(), run_typing)
	_apply_difficulty_extras()
	_set_typing_modal(false)
	if group != null and bool(loadout.get("found", false)):
		group.grant_options(world, loadout)
	_arm_meta(run.run_seed)
	run.variety_seed = run.run_seed
	EventBus.run_started.emit(run_seed)
	_arm_variety()
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_begin_sector()
	if _weapon_access_allowed():
		weapon_access.begin(run, world, true, autoplay, Callable())
	if swap_demo:
		_arm_swap_demo()


func _make_intent() -> Variant:
	if training_session and training_demo:
		return TrainingBot.new()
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
	select_starting_deck(run.deck_id)
	_run_discoveries.clear()
	_offer = []
	_route_offer = []
	_meta_open = false
	meta = RunMeta.new()
	meta.begin(run, profile, _draft_registry())
	arcade = RunArcade.new()
	arcade.begin_run()
	if not EventBus.enemy_destroyed.is_connected(_on_loot_kill):
		EventBus.enemy_destroyed.connect(_on_loot_kill)
	route_modifiers = ModifierDef.assign_to_map(run.sector_map, run.run_seed)
	_capture_difficulty()
	world.setup_run(power_layout, run.rules(), _starting_lives(), _make_intent(), run_typing)
	_apply_difficulty_extras()
	_set_typing_modal(false)
	_arm_meta(run.run_seed)
	world.score.score = run.score
	world.score.max_chain = int(run.stats.get("max_chain", 0))
	if arcade != null:
		var resumed_lives: int = arcade.on_score(run.score, world.lives)
		if resumed_lives > 0:
			world.lives += resumed_lives
			EventBus.lives_changed.emit(world.lives)
	for key in ["kills", "grazes", "deaths", "capsules"]:
		world.stats[key] = int(run.stats.get(key, 0))
	run.variety_seed = run.run_seed
	EventBus.run_started.emit(run.run_seed)
	_arm_variety()
	var build := run.rack.current()
	build.restore_bar(world.controller.receiver.bar)
	world.controller.weapons.fusion.adopt(build.absorbed, build.infused)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_begin_sector()


## Pause → Quit. The snapshot, if the shell saved one, is what Continue loads.
func return_to_title() -> void:
	weapon_access.cancel()
	var was_lab := weapon_lab != null
	_leave_weapon_lab()
	_leave_practice()
	_disarm_tutorial()
	training_session = was_lab
	get_tree().paused = false
	if world != null:
		world.tunnel.abort()
		world.running = false
	_offer.clear()
	_route_offer.clear()
	if _arcade_panel != null:
		_arcade_panel.hide_all()
	_set_state(State.TITLE)
	training_session = false


func start_weapon_lab() -> void:
	if state != State.TITLE or autoplay:
		return
	tutorial_pending = false
	_disarm_tutorial()
	training_session = true
	_lab_deck = selected_deck_id
	select_starting_deck(DEFAULT_DECK_ID)
	get_tree().paused = false
	run_typing = false
	meta = null
	arcade = null
	_meta_open = false
	_offer.clear()
	_route_offer.clear()
	route_modifiers.clear()
	run = RunState.new(TrainingSession.SEED)
	_capture_difficulty()
	var pilot := HumanIntent.new()
	pilot.follow_settings = true
	pilot.auto_fire = Settings.instance().auto_fire
	world.setup_run(power_layout, run.rules(), 3, pilot, false, true)
	world.weapon_rack = run.rack
	world.controller.weapons.bind_rack(run.rack, run.run_seed)
	_set_typing_modal(false)
	EventBus.run_started.emit(run.run_seed)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_use_level(0)
	world.hold_victory = true
	world.begin_sector(TrainingSession.sandbox_stage(stage), run.rules(), run.sector_rng(), 0)
	_set_state(State.PLAYING)
	EventBus.sector_started.emit(0, 1, "WEAPON LAB · Experiment / Esc to edit")
	WeaponLabConfig.set_archetype_provider(WeaponSystem.supported_archetypes)
	weapon_lab = WeaponLabSession.new()
	weapon_lab.name = "WeaponLabSession"
	weapon_lab.build_replaced_handler = world.controller.weapons.replace_build
	weapon_lab.exit_requested.connect(return_to_title)
	world.add_child(weapon_lab)
	weapon_lab.attach(world, run, get_node_or_null(UI_LAYER_PATH))
	EventBus.weapon_lab_active_changed.emit(true)
	weapon_lab.open_editor()


func edit_weapon_lab() -> void:
	if weapon_lab != null:
		weapon_lab.open_editor()


func _leave_weapon_lab() -> void:
	if weapon_lab == null:
		return
	weapon_lab.detach()
	world.controller.weapons.archetype_executor.close(&"lab_exit")
	weapon_lab.queue_free()
	weapon_lab = null
	world.clear_field()
	world.running = false
	select_starting_deck(_lab_deck)
	EventBus.weapon_lab_active_changed.emit(false)
	run = null


func _recover_weapon_lab() -> void:
	if weapon_lab == null:
		return
	weapon_lab.reset_arena()
	world.lives = 3
	world.finished = false
	world.running = true
	weapon_lab.open_editor()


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


func _read_training_cli() -> void:
	var cli := TrainingSession.parse_cli(OS.get_cmdline_user_args())
	if not bool(cli.get("training", false)) or autoplay:
		return
	training_demo = bool(cli.get("demo", false))
	tutorial_pending = true
	tutorial_lessons = cli.get("lessons", PackedStringArray())
	if training_demo:
		profile.read_only = true
	start_run.call_deferred(-1)


## The sandbox: a throwaway run on region 1's stage with no track and no
## typing segments. No meta, arcade, daily gift or pressure. The player's
## requested seed waits for the real run that follows.
func _start_training(requested_seed: int) -> void:
	var lessons := tutorial_lessons
	tutorial_lessons = PackedStringArray()
	_training_seed = requested_seed
	_training_then_play = lessons.is_empty() and not training_demo \
		and (profile == null or not profile.tutorial_seen)
	training_session = true
	get_tree().paused = false
	run_typing = false
	_apply_loadout_deck()
	run = RunFlowHelpers.create_run(TrainingSession.SEED, &"", selected_deck_id, 0, false, "", registry, 1)
	_run_discoveries.clear()
	_offer = []
	_route_offer = []
	_meta_open = false
	meta = null
	arcade = null
	route_modifiers = {}
	_capture_difficulty()
	world.setup_run(power_layout, run.rules(), _starting_lives(), _make_intent(), false, true)
	_set_typing_modal(false)
	if _arcade_panel != null:
		_arcade_panel.hide_all()
	if _meta_panel != null:
		_meta_panel.hide_wallet()
	EventBus.run_started.emit(run.run_seed)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	_use_level(0)
	world.hold_victory = false
	world.step_hook = Callable()
	world.begin_sector(TrainingSession.sandbox_stage(stage), run.rules(), run.sector_rng(), 0, null, 0)
	_set_state(State.PLAYING)
	EventBus.sector_started.emit(0, RunState.TOTAL_SECTORS, TrainingSession.SECTOR_NAME)
	_arm_tutorial(lessons)


func _arm_tutorial(lessons: PackedStringArray = PackedStringArray()) -> void:
	if world == null or world.controller == null:
		return
	_disarm_tutorial()
	tutorial = TutorialRange.new()
	tutorial.name = "TutorialRange"
	tutorial.finished.connect(_on_tutorial_finished)
	world.add_child(tutorial)
	tutorial.attach(world, power_layout, lessons, run, registry)
	if world.controller.intent_source is TutorialRange.TutorialIntent:
		var bot := (world.controller.intent_source as TutorialRange.TutorialIntent).inner as TrainingBot
		if bot != null:
			bot.range = tutorial


func _on_tutorial_finished(_completed: bool) -> void:
	var done := tutorial
	tutorial = null
	if profile != null and not profile.read_only:
		profile.tutorial_seen = true
		if done != null:
			for id in done.passed_lessons():
				profile.note_lesson(id)
		profile.save()
	if done != null and is_instance_valid(done):
		done.queue_free()
	if world != null:
		world.running = false
	_after_training.call_deferred()


## A first full course rolls straight into region 1 on the requested seed.
## A replay or a drill goes back to the title; the demo quits.
func _after_training() -> void:
	if not training_session:
		return
	training_session = false
	if training_demo:
		get_tree().quit()
		return
	if _training_then_play:
		start_run(_training_seed)
	else:
		return_to_title()


func _count_volley(_weapon: StringName, _at: Vector2) -> void:
	if not training_session and state in [State.PLAYING, State.BONUS]:
		_volleys += 1


func _count_cancels(_at: Vector2, count: int) -> void:
	if not training_session and state in [State.PLAYING, State.BONUS]:
		_cancels += count


func _remember_boss(boss_name: String) -> void:
	if training_session or autoplay or state != State.PLAYING or world.controller.intent_source is ReplayIntent:
		return
	for entity: Entity in [world.boss, world.mid_boss]:
		if is_instance_valid(entity) and entity.def is BossDef and entity.def.display_name == boss_name:
			BossPractice.remember(profile, entity.def as BossDef)


func start_practice(id: StringName, phase: int, speed: float, unlimited: bool) -> bool:
	if state != State.TITLE or autoplay or resume_state != null or replay_recording != null:
		return false
	for drill in BossPractice.roster(profile):
		if drill.target.id != id or phase < 0 or phase >= drill.target.phases.size() or speed not in BossPractice.SPEEDS:
			continue
		practice = drill
		practice.phase = phase
		practice.speed = speed
		practice.unlimited = unlimited
		practice.isolate(world)
		training_session = true
		_retry_practice()
		return true
	return false


func _retry_practice() -> void:
	if practice == null:
		return
	get_tree().paused = false
	meta = null
	arcade = null
	run_typing = false
	_meta_open = false
	if _meta_panel != null:
		_meta_panel.hide_wallet()
	if _arcade_panel != null:
		_arcade_panel.hide_all()
	level = practice.arena
	stage = level.stage
	LevelLibrary.activate(level)
	run = RunFlowHelpers.create_run(TrainingSession.SEED, level.id, selected_deck_id, 0, false, "", registry)
	practice.reset(world)
	_capture_difficulty()
	world.setup_run(power_layout, run.rules(), 3, _make_intent(), false, true)
	world.weapon_rack = run.rack
	world.controller.weapons.bind_rack(run.rack, run.run_seed)
	_set_typing_modal(false)
	EventBus.run_started.emit(run.run_seed)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	world.begin_sector(TrainingSession.sandbox_stage(stage), run.rules(), run.sector_rng(), 0, null, 0)
	_set_state(State.PLAYING)
	EventBus.sector_started.emit(0, 1, "PRACTICE · P%d · %d%% · R retry" % [practice.phase + 1, roundi(practice.speed * 100)])
	practice.spawn(world)


func _leave_practice() -> void:
	if practice != null:
		practice.restore(world)
		practice = null
		run = null
		training_session = false


func _on_restart_requested() -> void:
	if weapon_lab != null:
		_recover_weapon_lab()
		return
	if practice != null:
		_retry_practice()
		return
	if training_session and tutorial != null:
		tutorial.replay_lesson()
		return
	start_run(-1)


func _disarm_tutorial() -> void:
	var done := tutorial
	tutorial = null
	if done != null and is_instance_valid(done):
		if done.finished.is_connected(_on_tutorial_finished):
			done.finished.disconnect(_on_tutorial_finished)
		done.queue_free()


func _arm_variety() -> void:
	if run == null:
		return
	WeaveMods.ensure_listening()
	BuildRecipe.stamp(run.rack, run.run_seed)
	var live := run.rack.current()
	if live.recipe.is_empty():
		WeaveMods.ladder = RunVariety.capsule_ladder(run.run_seed)
	else:
		var next: Array[StringName] = []
		next.assign(live.recipe)
		WeaveMods.ladder = next
	WeaveMods.mod_queue = RunVariety.mod_queue(run.run_seed)
	WeaveMods.load_bank(live)
	if world == null:
		run.rack.announce(0.0)
		return
	world.weapon_rack = run.rack
	if world.controller != null and world.controller.weapons != null:
		world.controller.weapons.bind_rack(run.rack, run.run_seed)
	run.rack.announce(0.0)


func _arm_sector_variety() -> void:
	if run == null or world == null or run.variety_seed < 0:
		return
	world.featured_pickup = RunVariety.featured_pickup(run.variety_seed, run.sector)
	world.featured_left = 1
	if world.director != null:
		world.director.bonus_enemy = RunVariety.variant_def(run.variety_seed, run.sector)
		world.director.bonus_at = 8.0


func _on_weapon_swap_requested() -> void:
	if weapon_lab != null:
		return
	if state != State.PLAYING or run == null or run.rack == null or world == null or world.controller == null:
		return
	var weapons := world.controller.weapons
	if weapons == null:
		return
	var summary := weapons.weave.compact() if weapons.weave != null else ""
	if not run.rack.commit_swap(weapons.fusion, summary):
		return
	WeaponRack.rebind(run)
	weapons.swap_volleys = run.rack.bonus_volleys
	weapons.bind_rack(run.rack, run.run_seed)
	var modifier := _current_modifier()
	if modifier == null and run.variety_seed >= 0 and run.sector >= 1:
		modifier = RunVariety.mutator_def(run.variety_seed)
	var rules := rules_with_modifier(run.rules(), modifier)
	if meta != null:
		rules = meta.apply_relics(rules)
	world.apply_swapped_rules(rules)
	EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	var at := world.player.global_position if world.player != null else Vector2.ZERO
	VFX.play(&"fusion_absorb", at)
	EventBus.sound_requested.emit("power_up", 1.35)
	EventBus.post_pulse_requested.emit(0.15, 0.35, 0.18)
	run.rack.announce(1.0)


func _on_weapon_levels_changed(_slots: Array, _levels: Dictionary, _cursor: int, _labels: PackedStringArray) -> void:
	# setup_run announces the fresh empty bar before Continue has bound its rack.
	if run == null or world == null or world.controller == null or world.weapon_rack != run.rack:
		return
	run.rack.current().note_bar(world.controller.receiver.bar)


func _on_equipment_purchase(slot_id: StringName, _level: int, _at: Vector2) -> void:
	if run == null or world == null or world.controller == null or training_session:
		return
	var bar := world.controller.receiver.bar
	for slot in bar.layout.slots:
		if slot.id == slot_id and slot.exclusive_group == &"main":
			run.rack.current().primary_id = &""
			run.rack.current().clear_archetype()
			return


func _on_weave_changed(summary: String, _ids: PackedStringArray, _combo: StringName) -> void:
	if run == null or run.rack == null:
		return
	run.rack.current().summary = summary
	var flash := 0.0
	if run.rack.anim > 0.0:
		flash = clampf(run.rack.anim / WeaponRack.SWAP_ANIM, 0.0, 1.0)
	run.rack.announce(flash)


func _begin_sector() -> void:
	# Continue and bonus panels gate typing through the modal flag; a real
	# sector start owns the keyboard again and must re-open the typing UI.
	_set_typing_modal(false)
	if world.backdrop != null:
		world.backdrop.ambient_seed = run.run_seed
	_use_level(run.sector)
	var modifier := _current_modifier()
	if modifier == null and run.variety_seed >= 0 and run.sector >= 1:
		modifier = RunVariety.mutator_def(run.variety_seed)
	var sector_rules := rules_with_modifier(run.rules(), modifier)
	if meta != null:
		sector_rules = meta.apply_relics(sector_rules)
	world.hold_victory = false
	world.step_hook = Callable()
	var campaign := level != null and not run_typing and not training_session and not run.is_daily()
	world.begin_sector(stage, sector_rules, run.sector_rng(), run.sector_rank(), level.track if level else null, run.sector, campaign)
	if campaign:
		world.tunnel.arm(world, level, run.run_seed)
	_arm_sector_variety()
	if arcade != null:
		arcade.draw_for_sector(run.run_seed, run.sector)
	_set_state(State.PLAYING)
	if _arcade_panel != null and arcade != null:
		_arcade_panel.hide_prompt()
		_arcade_panel.show_objectives(arcade)
	EventBus.sector_started.emit(run.sector, RunState.TOTAL_SECTORS, level.display_name if level else stage.display_name)
	if _meta_panel != null and meta != null:
		_meta_panel.show_wallet(meta)


func _on_sector_finished(won: bool) -> void:
	if weapon_lab != null:
		_recover_weapon_lab.call_deferred()
		return
	if practice != null:
		_retry_practice.call_deferred()
		return
	if state == State.ENDED or state == State.CONTINUE or training_session:
		return
	var from_bonus := state == State.BONUS
	if from_bonus:
		_pay_bonus()
		if won:
			_open_draft()
			return
	var fled := world.boss_fled
	world.boss_fled = false
	if meta != null and meta.endless_active:
		if not won:
			if _try_open_continue(fled, true):
				return
			_end_run(meta.campaign_cleared)
		return
	# The final boss has to be killed. Warping out clears nothing, pays no
	# boss rewards, and must not open endless or a continue.
	if won and fled and run.is_final_sector():
		won = false
	if not won:
		if _try_open_continue(fled, false):
			return
		_close_sector(false)
		_end_run(false)
		return
	_close_sector(true)
	EventBus.sector_cleared.emit(run.sector)
	if run.is_final_sector():
		if _continue_endless():
			_enter_endless()
		else:
			_end_run(true)
		return
	if not from_bonus and _try_open_bonus():
		return
	_open_draft()


func _close_sector(won: bool) -> void:
	if arcade != null:
		_add_score(arcade.claim_objectives())
	if run != null:
		run.record_sector(world.stats, world.score.score, world.score.max_chain, won)
	if won and meta != null:
		meta.on_sector_cleared(run.sector)


func _open_draft() -> void:
	if _weapon_access_allowed() and weapon_access.begin(run, world, false, autoplay, _show_draft):
		return
	_show_draft()


func _weapon_access_allowed() -> bool:
	return run != null and not training_session and not run_typing and not run.is_daily() \
		and not world.controller.intent_source is ReplayIntent


func _show_draft() -> void:
	var draft_registry := _draft_registry()
	_offer = run.roll_draft(draft_registry)
	var group := _live_group()
	if group != null and not _offer.is_empty():
		var salt := SeededRng.derive(run.run_seed, "draft-balance:%d" % run.sector)
		var shaped: Array = group.balance_offer(draft_registry, run.upgrade_ids, salt, _offer)
		_offer = RunVariety.balanced(_offer, shaped)
	if _offer.is_empty():
		_offer_routes()
		return
	if _draft_picker:
		_draft_picker.setup(draft_registry, run._draft_rng, run.upgrade_ids)
		_draft_picker.preview_rack = run.rack
		_draft_picker.include_identities = run.variety_seed >= 0
		_draft_picker.target_slot = run.rack.active if run.rack != null else 0
		_draft_picker.legendary_id = RunVariety.legendary_id(draft_registry, run.variety_seed) if run.variety_seed >= 0 else &""
	_set_state(State.DRAFT, AUTOPLAY_PICK_DELAY)
	EventBus.upgrades_offered.emit(_offer)


## Lives at zero can continue. A boss escape never can, and the bot declines
## so a scripted death still ends the run in the same call.
func _try_open_continue(fled: bool, endless: bool) -> bool:
	if autoplay or arcade == null or world == null:
		return false
	if not arcade.death_can_continue(world.lives, fled):
		return false
	arcade.open_continue(world.score.score, endless)
	world.running = false
	_set_typing_modal(true)
	_set_state(State.CONTINUE)
	if _arcade_panel != null:
		_arcade_panel.show_continue(arcade)
	return true


func _accept_continue() -> void:
	if arcade == null or state != State.CONTINUE or world == null:
		return
	var result: Dictionary = arcade.accept_continue()
	if not bool(result.get("ok", false)):
		_decline_continue()
		return
	world.lives = int(result.get("lives", 0))
	world.score.score = int(result.get("score", 0))
	world.score.chain = 0
	if world.controller != null:
		world.controller.can_respawn = true
	if run != null:
		run.score = world.score.score
	var endless: bool = arcade.resume_endless
	EventBus.lives_changed.emit(world.lives)
	if endless:
		world.finished = false
		world.running = true
		_set_typing_modal(false)
		_set_state(State.PLAYING)
		if _arcade_panel != null:
			_arcade_panel.hide_prompt()
			_arcade_panel.show_objectives(arcade)
		EventBus.score_changed.emit(world.score.score, 0, world.score.multiplier(), world.score.chain)
		return
	_begin_sector()
	EventBus.score_changed.emit(world.score.score, 0, world.score.multiplier(), world.score.chain)


func _decline_continue() -> void:
	if arcade == null or state != State.CONTINUE:
		return
	var endless: bool = arcade.resume_endless
	arcade.decline_continue()
	if _arcade_panel != null:
		_arcade_panel.hide_prompt()
	if endless:
		if arcade != null:
			_add_score(arcade.claim_objectives())
		if run != null and world != null:
			run.score = world.score.score
		_end_run(meta.campaign_cleared if meta != null else false)
		return
	_close_sector(false)
	_end_run(false)


func _try_open_bonus() -> bool:
	if arcade == null or world == null or run == null:
		return false
	if not arcade.should_offer_bonus(world.tick_count, run.is_final_sector(), autoplay):
		return false
	if not arcade.open_bonus():
		return false
	_arm_bonus_field()
	_set_state(State.BONUS)
	_set_typing_modal(true)
	if _arcade_panel != null:
		_arcade_panel.show_bonus(arcade)
	return true


func _arm_bonus_field() -> void:
	world.boss = null
	world.mid_boss = null
	world.boss_fled = false
	world.finished = false
	world.hold_victory = false
	world.clear_field()
	world.step_hook = Callable(self, "_on_bonus_tick")
	if world.controller != null and world.controller.health != null:
		world.controller.health.invulnerable_time = BonusStageRules.DURATION_S + 1.0
	for at in RunArcade.bonus_medal_positions():
		world.pickups.spawn(PickupField.MEDAL_ID, at)
	world.running = true


func _on_bonus_tick(dt: float, _enemies_alive: int) -> void:
	if arcade == null:
		return
	arcade.advance_clock(dt)
	if _arcade_panel != null:
		_arcade_panel.refresh(arcade)
	if arcade.bonus_finished():
		_pay_bonus()
		_open_draft()


func _cash_out_bonus() -> void:
	if state != State.BONUS:
		return
	_pay_bonus()
	_open_draft()


func _pay_bonus() -> void:
	if arcade == null or world == null or not arcade.bonus_open:
		return
	world.running = false
	world.finished = true
	world.step_hook = Callable()
	_add_score(arcade.cash_out_bonus())
	if world.controller != null and world.controller.health != null:
		world.controller.health.invulnerable_time = 0.0
	world.clear_field()
	if _arcade_panel != null:
		_arcade_panel.hide_prompt()


func _add_score(points: int) -> void:
	if points <= 0 or world == null:
		return
	world.score.score += points
	if run != null:
		run.score = world.score.score
	EventBus.score_changed.emit(world.score.score, points, world.score.multiplier(), world.score.chain)


func _on_upgrade_chosen(id: StringName) -> void:
	if weapon_access.active():
		return
	if state != State.DRAFT or run == null:
		return
	var slot := run.rack.active if run.rack != null else 0
	if _draft_picker != null:
		slot = _draft_picker.target_slot
	var gained := 0
	if run.rack == null:
		gained = RunFlowHelpers.apply_upgrade_choice(run, _offer, id)
	else:
		var installed := false
		for card in _offer:
			if card.id == id and run.rack.install(slot, card):
				gained = int(card.effects.get("extra_lives", 0))
				installed = true
				break
		if not installed:
			return
	_offer = []
	if gained > 0:
		world.lives += gained
		EventBus.lives_changed.emit(world.lives)
	if run.rack == null or slot == run.rack.active:
		EventBus.upgrades_changed.emit(run.upgrades.duplicate())
	if run.rack != null:
		run.rack.announce(0.0)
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
	if open and world.controller != null:
		world.feel.kit.cancel_charge(&"modal")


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
	_arm_sector_variety()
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


func _ensure_arcade_panel() -> void:
	var ui_layer := get_node_or_null(UI_LAYER_PATH)
	if ui_layer == null:
		return
	_arcade_panel = ui_layer.get_node_or_null("RunArcadePanel") as RunArcadePanel
	if _arcade_panel == null:
		_arcade_panel = ARCADE_PANEL.new()
		_arcade_panel.name = "RunArcadePanel"
		ui_layer.add_child(_arcade_panel)
	if not _arcade_panel.accepted.is_connected(_accept_continue):
		_arcade_panel.accepted.connect(_accept_continue)
		_arcade_panel.declined.connect(_decline_continue)
		_arcade_panel.cashed_out.connect(_cash_out_bonus)


func _ensure_arcade_hooks() -> void:
	if not EventBus.score_changed.is_connected(_on_arcade_score):
		EventBus.score_changed.connect(_on_arcade_score)
	if not EventBus.enemy_destroyed.is_connected(_on_arcade_kill):
		EventBus.enemy_destroyed.connect(_on_arcade_kill)
	if not EventBus.player_died.is_connected(_on_arcade_died):
		EventBus.player_died.connect(_on_arcade_died)
	if not EventBus.shield_hit.is_connected(_on_arcade_shield):
		EventBus.shield_hit.connect(_on_arcade_shield)
	if not EventBus.pickup_collected.is_connected(_on_arcade_pickup):
		EventBus.pickup_collected.connect(_on_arcade_pickup)
	if not EventBus.boss_defeated.is_connected(_on_arcade_boss):
		EventBus.boss_defeated.connect(_on_arcade_boss)
	if not EventBus.stage_progress.is_connected(_on_arcade_progress):
		EventBus.stage_progress.connect(_on_arcade_progress)


func _on_arcade_score(total: int, _base: int, _mult: float, _chain: int) -> void:
	if arcade == null or world == null:
		return
	if state == State.TITLE or state == State.ENDED:
		return
	var gained: int = arcade.on_score(total, world.lives)
	if gained <= 0:
		return
	world.lives += gained
	EventBus.lives_changed.emit(world.lives)
	EventBus.extend_granted.emit(gained)
	if _arcade_panel != null:
		_arcade_panel.refresh(arcade)


func _on_arcade_kill(_enemy_id: StringName, _at: Vector2, _points: int) -> void:
	if not _arcade_playing():
		return
	arcade.note_kill()
	_refresh_arcade()


func _on_arcade_died(_at: Vector2, _lives_left: int) -> void:
	if not _arcade_playing():
		return
	arcade.note_hit()
	_refresh_arcade()


func _on_arcade_shield(_at: Vector2) -> void:
	if not _arcade_playing():
		return
	arcade.note_hit()
	_refresh_arcade()


func _on_arcade_pickup(pickup_id: StringName, _at: Vector2) -> void:
	if arcade == null or pickup_id != PickupField.MEDAL_ID:
		return
	if state == State.PLAYING:
		arcade.note_medal(true, false)
	elif state == State.BONUS:
		arcade.note_medal(false, true)
	else:
		return
	if _arcade_panel != null:
		_arcade_panel.refresh(arcade)


func _on_arcade_boss(_name: String, _at: Vector2) -> void:
	if not _arcade_playing() or world == null:
		return
	arcade.note_boss(world.ctx.time)
	_refresh_arcade()


func _on_arcade_progress(_fraction: float) -> void:
	if not _arcade_playing() or world == null:
		return
	arcade.note_time(world.ctx.time)


func _arcade_playing() -> bool:
	return arcade != null and state == State.PLAYING


func _refresh_arcade() -> void:
	if _arcade_panel != null and arcade != null:
		_arcade_panel.refresh(arcade)


## The bot's draft taste: weapon rewiring first (it films best), then rare.
static func autoplay_pick(offer: Array[UpgradeDef]) -> UpgradeDef:
	return RunFlowHelpers.autoplay_pick(offer)


## Autoplay always takes the first offered route.
static func autoplay_pick_route(offer: Array[RunState.RouteNode]) -> RunState.RouteNode:
	return RunFlowHelpers.autoplay_pick_route(offer)


func _end_run(won: bool) -> void:
	if state == State.ENDED or practice != null:
		return
	world.step_hook = Callable()
	world.hold_victory = false
	world.running = false
	_set_typing_modal(true)
	_meta_open = false
	if _meta_panel != null:
		_meta_panel.close_prompt()
		_meta_panel.hide_wallet()
	if _arcade_panel != null:
		_arcade_panel.hide_all()
	var mode := _run_mode()
	var previous_best := profile.best(mode) if profile != null else 0
	var is_best := _record_run(won)
	if meta != null and not autoplay:
		meta.finish_unlocks(profile)
	var stats := RunFlowHelpers.end_run_stats(run, mode, is_best, _run_discoveries)
	stats["previous_best"] = previous_best
	stats["build_lines"] = BuildShowcase.lines(run.rack, meta.relics if meta != null else null)
	stats["volleys"] = _volleys
	stats["cancels"] = _cancels
	if meta != null:
		meta.stamp_stats(stats)
	if arcade != null:
		arcade.stamp(stats)
	stats["difficulty"] = DifficultyLevel.id_name(run_difficulty)
	stats["difficulty_label"] = DifficultyLevel.label(run_difficulty)
	if not _score_is_ranked(won):
		stats["unranked"] = true
	var mode_text := RunOptions.mode_label(run.pressure, run.is_daily(), run.daily_date, run_typing)
	if run_difficulty != DifficultyLevel.Id.NORMAL:
		mode_text = "%s · %s" % [mode_text, DifficultyLevel.label(run_difficulty)]
	stats["mode_label"] = mode_text
	_append_history(won, stats, _now_unix())
	world.running = false
	_set_state(State.ENDED, AUTOPLAY_RESTART_DELAY)
	EventBus.run_ended.emit(won, stats)
	if is_best:
		var group := _live_group()
		if group != null:
			group.keep_best()
		EventBus.new_best.emit(run.score, mode)


func _capture_difficulty() -> void:
	run_difficulty = DifficultyLevel.clamp_id(Settings.instance().difficulty)
	if world != null:
		world.difficulty.set_level(run_difficulty)


func _starting_lives() -> int:
	var stock := run.start_lives()
	var bonus := DifficultyLevel.extra_lives(run_difficulty)
	if bonus == 0:
		return stock
	return stock + bonus


func _apply_difficulty_extras() -> void:
	var mult := DifficultyLevel.scrap_mult(run_difficulty)
	if meta != null and meta.scrap != null and mult != 1.0:
		meta.scrap.scrap_mult = mult
	var extra := DifficultyLevel.bonus_continues(run_difficulty)
	if arcade != null and extra != 0:
		arcade.continues.continue_limit = ContinueRules.MAX_CONTINUES + extra


## Region 1 keeps the old board rule. A later start is ranked only on a full clear.
func _score_is_ranked(won: bool) -> bool:
	if practice != null:
		return false
	var continued := arcade != null and arcade.continues.disqualifies_leaderboard()
	var start := run.campaign_start if run != null else 1
	return StageCampaign.score_is_ranked(start, won, run_difficulty, continued)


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
	if autoplay or profile == null or practice != null:
		return false
	# A continue keeps the clear and the play, but the score stays off the
	# board and off the profile best. Posting 0 cannot raise a best.
	var ranked: bool = _score_is_ranked(won)
	var posted := run.score if ranked else 0
	var is_best := profile.record_run(_run_mode(), posted, won, run.pressure, run.daily_date)
	profile.save()
	return is_best and ranked


## Appends the finished run to the on-disk history. Read-only profiles (bot
## runs and test runs) never write. `at_unix` comes from the caller so tests
## can pin the clock.
func _append_history(won: bool, stats: Dictionary, at_unix: int) -> void:
	if profile == null or profile.read_only or run == null or practice != null:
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
		"difficulty": String(stats.get("difficulty", DifficultyLevel.id_name(DifficultyLevel.Id.NORMAL))),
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
	if autoplay or state != State.PLAYING or training_session:
		return
	var discovery := RunFlowHelpers.record_fusion_discovery(profile, recipe_id)
	if not discovery.discovered:
		return
	_run_discoveries.append(discovery.display_name)
	EventBus.fusion_discovered.emit(recipe_id)


## Film helper. Slot A is Sun Lance, slot B is Event Horizon, then one swap.
func _arm_swap_demo() -> void:
	if run == null or run.rack == null:
		return
	var live := run.rack.slots[0]
	live.summary = "Sun Lance"
	live.from_capsules = [&"spread", &"pierce", &"burn"]
	WeaveMods.load_bank(live)
	var parked := run.rack.slots[1]
	parked.summary = "Event Horizon"
	parked.from_capsules = [&"orbit", &"return", &"void"]
	parked.manual = [&"void_shard"]
	run.rack.announce(0.0)
	_swap_demo_left = 2.2
	_swap_demo_fired = false


func _tick_swap_demo(delta: float) -> void:
	if not swap_demo or _swap_demo_left < 0.0:
		return
	_swap_demo_left -= delta
	if _swap_demo_left > 0.0:
		return
	if not _swap_demo_fired:
		_swap_demo_fired = true
		_swap_demo_left = 1.5
		_on_weapon_swap_requested()
		return
	get_tree().quit()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	match state:
		State.TITLE:
			if autoplay and _tick_timer(delta):
				start_run(-1)
		State.PLAYING:
			_tick_swap_demo(delta)
		State.DRAFT:
			if autoplay and _tick_timer(delta) and not _offer.is_empty():
				var pick := autoplay_pick(_offer)
				if _draft_picker != null and run.rack != null and not run.rack.current().can_install(pick):
					_draft_picker.target_slot = 1 - run.rack.active
				EventBus.upgrade_chosen.emit(pick.id)
		State.ROUTE:
			if autoplay and _tick_timer(delta) and not _route_offer.is_empty():
				EventBus.route_chosen.emit(autoplay_pick_route(_route_offer).id)
		State.CONTINUE:
			if arcade != null:
				arcade.advance_clock(delta)
				if _arcade_panel != null:
					_arcade_panel.refresh(arcade)
				if arcade.continue_expired():
					_decline_continue()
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
	if weapon_access.active():
		return
	if weapon_lab != null and weapon_lab.editor_open():
		return
	if practice != null and not get_tree().paused and event.is_action_pressed("restart"):
		_retry_practice()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event.is_action_pressed("toggle_film_mode"):
		film_mode = not film_mode
		EventBus.film_mode_changed.emit(film_mode)
	elif event.is_action_pressed("pause") and state == State.PLAYING:
		get_tree().paused = not get_tree().paused
		if get_tree().paused and world.controller != null:
			world.feel.kit.cancel_charge(&"pause")
		EventBus.pause_toggled.emit(get_tree().paused)
