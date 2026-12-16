class_name MetaShell
extends CanvasLayer
## Menu, shell and meta glue. Lives on the UI layer for the whole session and
## is the only place these standalone modules meet the running game.
## Headless runs write under user://meta_shell_scratch so CI never touches a
## player's real files. Tests can point the static paths at their own temps.

const SCRATCH_DIR := "user://meta_shell_scratch"
const SEED_REJECTED := -2
const STRINGS := {
	"meta.scores": "LOCAL SCORES",
	"meta.bestiary": "BESTIARY",
	"meta.seed": "SEED",
	"meta.access": "ACCESS",
	"meta.weekly": "WEEKLY {week}",
	"meta.continue": "CONTINUE",
	"meta.replay": "REPLAY",
	"meta.close": "CLOSE",
	"meta.summary": "Best {best}    Runs {runs}    Win rate {rate}",
	"meta.board": "TOP SCORES",
	"meta.recent": "RECENT RUNS",
	"meta.empty_scores": "No saved runs yet.",
	"meta.empty_bestiary": "No enemies logged yet. Shoot one and it stays in the codex.",
	"meta.bestiary_count": "Seen {seen} / {total}",
	"meta.sector_short": "sector {n}",
	"meta.run_stats": "RUN STATS",
	"meta.rank": "Local rank {rank}",
	"meta.share": "Share code",
	"meta.bad_code": "That code doesn't check out.",
	"meta.seed_placeholder": "seed or share code",
	"meta.pilot": "Pilot name",
	"meta.loadout": "LOADOUT",
	"meta.loadout_named": "LOADOUT {name}",
	"meta.seed_help": "Type a number or a share code. WEEKLY starts the shared UTC week seed. The D toggle still starts the local Daily Run.",
	"meta.daily_line": "UTC daily seed {seed} for {date}.",
	"meta.weekly_line": "Weekly {week} seed {seed}.",
	"meta.featured": "Featured ids (not granted): {ids}",
	"meta.telemetry": "Save local telemetry (this device only)",
	"meta.hints": "Tutorial hints",
	"meta.colorblind": "Colour assist",
	"meta.contrast": "High-contrast bullets",
	"meta.speed": "Game speed",
	"meta.fire_toggle": "Fire toggles instead of holding",
	"meta.flash": "Reduce flashes",
	"meta.large_hud": "Large HUD",
	"meta.cb_none": "None",
	"meta.cb_protan": "Protanopia",
	"meta.cb_deutan": "Deuteranopia",
	"meta.cb_tritan": "Tritanopia",
	"hint.capsule": "Grab capsules to collect power, then spend it with X.",
	"hint.graze": "Skimming enemy bullets builds power. Fly close, not into them.",
	"hint.low_shield": "Shield is low. Break line of fire and let it recharge.",
	"hint.boss_warning": "Boss incoming. Save a burst for its warning window.",
	"hint.fusion": "Fusion ready. Matching tags in your bar ignite it.",
	"hint.parry": "Parry with {parry}. Shots in reach are cancelled. Laser, energy and plasma reflect.",
	"hint.shield_buy": "Shield slot. Buy it with {power}. It spends hits before you lose a life.",
	"hint.weapon_mod": "Buy the highlighted weapon mod with {power}.",
}

static var shared_strings: StringTable
static var history_path := ""
static var bestiary_path := ""
static var access_path := ""
static var hint_path := ""
static var telemetry_path := ""
static var snapshot_path := ""
static var replay_path := ""
static var board_path := ""
static var prefs_path := ""
static var preset_path := ""
static var ghost_path := ""
static var record_in_headless := false

var history := RunHistory.new()
var leaderboard := LocalLeaderboard.new()
var bestiary := Bestiary.new()
var hints := HintScheduler.new()
var jit := JitHints.new()
var telemetry := RunTelemetry.new()
var access := AccessibilityOptions.new()
var minimap := MinimapModel.new()
var overlay: MetaOverlay
var minimap_view: MetaMinimap
var title_screen: TitleScreen
var menu_root: VBoxContainer
var scores_button: Button
var weekly_button: Button
var continue_button: Button
var replay_button: Button
var loadout_button: Button
var name_edit: LineEdit
var group: MetaGroup
var _menu_buttons: Array[Button] = []

var pilot_name := LocalLeaderboard.DEFAULT_NAME
var telemetry_opt_in := false
var last_hint := ""
var last_rank := -1
var last_duration_s := 0.0
var last_stats: Dictionary = {}

var _history_file := ""
var _bestiary_file := ""
var _access_file := ""
var _hint_file := ""
var _telemetry_file := ""
var _snapshot_file := ""
var _replay_file := ""
var _board_file := ""
var _prefs_file := ""
var _preset_file := ""
var _ghost_file := ""
var _recording: InputRecording
var _playing := false
var _replaying := false
var _resuming := false
var _film := false
var _sector := 0
var _run_ticks := 0
var _deaths := 0
var _shield_hits := 0
var _run_seed := 0
var _bestiary_dirty := false
var _map_ready := false
var _player_pos := Vector2.ZERO
var _enemy_names: Dictionary = {}
var _enemy_total := -1
var _palette_base: Dictionary = {}
var _speed_applied := false
var _panel: RunOptionsPanel
var _cli: Dictionary = {}
## Hint waiting out the cooldown. Only the mechanic tips retry; the older
## hints stay one-shot so their tests keep a single notify.
var _hint_hold := ""
var _mod_slot: PowerSlotDef
const _HINT_RETRY: Array[String] = ["first_deflectable", "first_shield", "first_mod"]


static func strings() -> StringTable:
	if shared_strings == null:
		shared_strings = StringTable.new()
		shared_strings.add_locale(StringTable.DEFAULT_LOCALE, STRINGS)
	return shared_strings


static func loc_key(key: String, args: Dictionary = {}) -> String:
	return strings().tr_key(key, args)


static func find_from(node: Node) -> MetaShell:
	var current := node
	while current != null:
		var found := current.get_node_or_null("MetaShell") as MetaShell
		if found != null:
			return found
		current = current.get_parent()
	return null


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cli = CliArgs.from_os()
	_bind_paths()
	_load_state()
	overlay = MetaOverlay.new()
	overlay.name = "Overlay"
	overlay.shell = self
	add_child(overlay)
	minimap_view = MetaMinimap.new()
	minimap_view.name = "Minimap"
	minimap_view.model = minimap
	add_child(minimap_view)
	_connect_bus()


func release_session() -> void:
	if AccessibilityOptions.live == access:
		AccessibilityOptions.live = null
	if _speed_applied:
		Engine.time_scale = 1.0
		_speed_applied = false
	if not _palette_base.is_empty() and (access.colorblind_mode != 0 or access.high_contrast_bullets):
		_write_palette(_palette_base)
		_palette_base.clear()


func _exit_tree() -> void:
	release_session()


func _bind_paths() -> void:
	_history_file = _resolve(history_path, RunHistory.DEFAULT_PATH)
	_bestiary_file = _resolve(bestiary_path, Bestiary.PATH)
	_access_file = _resolve(access_path, AccessibilityOptions.DEFAULT_PATH)
	_hint_file = _resolve(hint_path, "user://hint_scheduler.json")
	_telemetry_file = _resolve(telemetry_path, "user://telemetry_last.csv")
	_snapshot_file = _resolve(snapshot_path, RunSnapshot.DEFAULT_PATH)
	_replay_file = _resolve(replay_path, InputRecording.DEFAULT_PATH)
	_board_file = _resolve(board_path, "user://leaderboard.json")
	_prefs_file = _resolve(prefs_path, "user://meta_prefs.cfg")
	_preset_file = _resolve(preset_path, "user://loadout_presets.json")
	_ghost_file = _resolve(ghost_path, "user://best_ghost.bin")


func _resolve(override: String, fallback: String) -> String:
	if override != "":
		return override
	if DisplayServer.get_name() == "headless":
		DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)
		return SCRATCH_DIR.path_join(fallback.get_file())
	return fallback


func _load_state() -> void:
	group = MetaGroup.new()
	group.preset_path = _preset_file
	group.ghost_path = _ghost_file
	group.load_files()
	_reload_history()
	bestiary.load(_bestiary_file)
	access.load(_access_file)
	access.changed.connect(_on_access_changed)
	AccessibilityOptions.live = access
	_load_hints()
	_load_prefs()
	leaderboard.load_json(_board_file)
	if access.colorblind_mode != 0 or access.high_contrast_bullets:
		_tint_palette()
	_apply_hud()
	_apply_speed()


func _connect_bus() -> void:
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.state_changed.connect(_on_state)
	EventBus.pause_toggled.connect(_on_pause)
	EventBus.sector_started.connect(_on_sector_started)
	EventBus.sector_cleared.connect(_on_sector_cleared)
	EventBus.enemy_damaged.connect(_on_enemy_damaged)
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.pickup_collected.connect(func(_id: StringName, _at: Vector2) -> void:
		_notify("first_capsule")
		_telemetry(RunTelemetry.KIND_CAPSULE, {"count": 1}))
	EventBus.grazed.connect(func(_at: Vector2, _total: int) -> void:
		_notify("first_graze")
		_telemetry(RunTelemetry.KIND_GRAZE, {"count": 1}))
	EventBus.shield_hit.connect(func(_at: Vector2) -> void:
		_shield_hits += 1
		if _shield_hits >= 2:
			_notify("low_shield")
		_telemetry(RunTelemetry.KIND_DAMAGE, {"amount": 1}))
	EventBus.boss_warning.connect(func(boss_name: String) -> void:
		if _in_training():
			return
		_notify("first_boss_warning")
		if boss_name != "":
			bestiary.seen(StringName(boss_name), _sector))
	EventBus.fusion_ignited.connect(func(_id: StringName, _at: Vector2) -> void:
		_notify("first_fusion"))
	EventBus.power_bar_changed.connect(_on_power_bar)
	EventBus.player_died.connect(func(_at: Vector2, _lives: int) -> void:
		_deaths += 1
		_telemetry(RunTelemetry.KIND_DEATH, {"count": 1}))
	EventBus.score_changed.connect(func(_score: int, base_points: int, _mult: float, _chain: int) -> void:
		_telemetry(RunTelemetry.KIND_SCORE, {"points": base_points}))
	EventBus.film_mode_changed.connect(func(on: bool) -> void: _film = on)
	EventBus.level_changed.connect(_on_level_changed)


func attach_title(title: TitleScreen) -> void:
	title_screen = title
	_panel = title.options_panel
	title.seed_edit.placeholder_text = loc_key("meta.seed_placeholder")
	title.seed_edit.max_length = 64
	AccessibilityOptions.live = access
	if menu_root != null and is_instance_valid(menu_root):
		_chain_focus(title.start_button, _visible_menu_buttons(), name_edit)
		_refresh_title_buttons()
		return
	menu_root = VBoxContainer.new()
	menu_root.name = "MetaButtons"
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_theme_constant_override("separation", 6)
	menu_root.anchor_left = 1.0
	menu_root.anchor_right = 1.0
	menu_root.offset_left = -260.0
	menu_root.offset_top = 118.0
	menu_root.offset_right = -24.0
	menu_root.offset_bottom = 646.0
	menu_root.clip_contents = true
	# On the shell, not the title, so hiding the title during a run does not
	# hide the overlay and freeing the title does not free the buttons.
	add_child(menu_root)
	var buttons: Array[Button] = []
	scores_button = _menu_button("meta.scores", open_scores)
	buttons.append(scores_button)
	buttons.append(_menu_button("meta.bestiary", open_bestiary))
	buttons.append(_menu_button("meta.seed", open_seed))
	buttons.append(_menu_button("meta.access", open_access))
	weekly_button = Button.new()
	weekly_button.text = loc_key("meta.weekly", {"week": String(weekly_info().get("week", ""))})
	_clip_menu_button(weekly_button)
	weekly_button.pressed.connect(start_weekly)
	menu_root.add_child(weekly_button)
	buttons.append(weekly_button)
	loadout_button = Button.new()
	loadout_button.name = "LoadoutButton"
	loadout_button.text = loadout_label()
	_clip_menu_button(loadout_button)
	loadout_button.pressed.connect(_on_loadout_pressed)
	menu_root.add_child(loadout_button)
	buttons.append(loadout_button)
	continue_button = _menu_button("meta.continue", continue_run)
	buttons.append(continue_button)
	replay_button = _menu_button("meta.replay", replay_last)
	buttons.append(replay_button)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = loc_key("meta.pilot")
	name_edit.max_length = LocalLeaderboard.NAME_MAX_LEN
	name_edit.text = pilot_name
	name_edit.text_changed.connect(_on_pilot_name)
	menu_root.add_child(name_edit)
	_menu_buttons = buttons
	_chain_focus(title.start_button, _visible_menu_buttons(), name_edit)
	_refresh_title_buttons()


func detach_title(title: TitleScreen) -> void:
	if title_screen == title:
		title_screen = null
		_panel = null
	if menu_root != null and is_instance_valid(menu_root):
		menu_root.visible = false


func attach_pause_if_present() -> void:
	var ui := get_parent()
	if ui == null:
		return
	var menu := ui.get_node_or_null("PauseMenu") as PauseMenu
	if menu != null:
		attach_pause(menu)


func attach_pause(menu: PauseMenu) -> void:
	if menu.menu.get_node_or_null("BestiaryButton") != null:
		return
	var quit := menu.quit_button
	var keys: Array[String] = ["meta.bestiary", "meta.seed", "meta.access"]
	var names: Array[String] = ["BestiaryButton", "SeedButton", "AccessButton"]
	var calls: Array[Callable] = [Callable(self, "open_bestiary"), Callable(self, "open_seed"), Callable(self, "open_access")]
	for i in keys.size():
		var button := Button.new()
		button.name = names[i]
		button.text = loc_key(keys[i])
		button.pressed.connect(calls[i])
		menu.menu.add_child(button)
		menu.menu.move_child(button, quit.get_index())
	var ordered: Array[Button] = []
	for child in menu.menu.get_children():
		if child is Button:
			ordered.append(child as Button)
	menu._buttons = ordered


func is_open() -> bool:
	return overlay != null and overlay.visible


func open_scores() -> void:
	overlay.open_scores()


func open_bestiary() -> void:
	overlay.open_bestiary()


func open_seed() -> void:
	overlay.open_seed(current_code())


func open_access() -> void:
	overlay.open_access()


func consume_seed_text(text: String, panel: RunOptionsPanel) -> int:
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return -1
	if trimmed.is_valid_int() and not trimmed.begins_with("+"):
		var as_int := int(trimmed)
		if as_int < 0:
			return -1
		return as_int
	var desc := SeedCode.decode(trimmed, {})
	if desc.is_empty():
		return SEED_REJECTED
	_apply_seed_desc(desc, panel)
	return int(desc.get("seed", -1))


func _on_loadout_pressed() -> void:
	cycle_loadout(1)


func cycle_loadout(direction: int = 1) -> void:
	if group == null:
		return
	group.cycle(direction)
	if loadout_button != null:
		loadout_button.text = loadout_label()


func loadout_label() -> String:
	if group == null or group.selected == "":
		return loc_key("meta.loadout")
	return loc_key("meta.loadout_named", {"name": group.selected})


func start_weekly() -> void:
	var info := weekly_info()
	if _panel != null and _panel.daily:
		_panel.toggle_daily()
	if _panel == null or not _panel.set_pressure(0):
		EventBus.run_options_changed.emit(0, false)
	if is_open():
		overlay.hide_page()
	StageCampaign.arm(1)
	EventBus.start_requested.emit(int(info.get("weekly_seed", -1)))


func weekly_info() -> Dictionary:
	var date := DailySeed.date_from_unix(int(Time.get_unix_time_from_system()))
	var year := int(date.get("year", 1970))
	var month := int(date.get("month", 1))
	var day := int(date.get("day", 1))
	var weekly := DailySeed.seed_for_week(year, month, day)
	var pool: Array[String] = []
	var registry := UpgradeRegistry.load_dir()
	for def in registry.all():
		pool.append(String(def.id))
	var picked := DailySeed.modifier_pick(weekly, pool, 3)
	var featured := PackedStringArray()
	for id in picked:
		featured.append(id)
	return {
		"year": year,
		"month": month,
		"day": day,
		"week": DailySeed.week_key(year, month, day),
		"daily_seed": DailySeed.seed_for_date(year, month, day),
		"weekly_seed": weekly,
		"featured": featured,
	}


func current_code() -> String:
	var rc := _controller()
	if rc != null and rc.run != null and rc.state != RunController.State.TITLE and rc.state != RunController.State.ENDED:
		return code_for_run(rc.run)
	if not last_stats.is_empty():
		return code_for_stats(last_stats)
	return ""


func code_for_run(run: RunState) -> String:
	if run == null or run.run_seed < 0 or run.run_seed > SeedCode.MAX_SEED:
		return ""
	var mode := "normal"
	var pressure := 0
	if run.is_daily():
		mode = "daily"
	elif run.pressure > 0:
		mode = "pressure"
		pressure = run.pressure
	return SeedCode.encode({
		"seed": run.run_seed,
		"mode": mode,
		"pressure": pressure,
		"modifier_ids": [],
	}, {})


func code_for_stats(stats: Dictionary) -> String:
	var seed := int(stats.get("seed", -1))
	if seed < 0 or seed > SeedCode.MAX_SEED:
		return ""
	var mode_name := String(stats.get("mode", "normal"))
	var mode := "normal"
	var pressure := 0
	if mode_name == "daily":
		mode = "daily"
	elif mode_name.begins_with("pressure_"):
		mode = "pressure"
		pressure = clampi(int(mode_name.trim_prefix("pressure_")), 0, SeedCode.MAX_PRESSURE)
	elif mode_name != "normal":
		return ""
	return SeedCode.encode({
		"seed": seed,
		"mode": mode,
		"pressure": pressure,
		"modifier_ids": [],
	}, {})


func save_snapshot() -> bool:
	var rc := _controller()
	if rc == null or rc.run == null or rc.training_session:
		return false
	if rc.world != null:
		rc.run.score = rc.world.score.score
		rc.run.stats["max_chain"] = rc.world.score.max_chain
		for key in ["kills", "grazes", "deaths", "capsules"]:
			rc.run.stats[key] = int(rc.world.stats.get(key, 0))
	flush_bestiary()
	return RunSnapshot.save(rc.run, _snapshot_file) == OK


func continue_run() -> bool:
	var resumed := RunSnapshot.load(_snapshot_file)
	var rc := _controller()
	if resumed == null or rc == null:
		return false
	_resuming = true
	rc.resume_state = resumed
	if is_open():
		overlay.hide_page()
	EventBus.start_requested.emit(resumed.run_seed)
	return true


func replay_last() -> bool:
	var rec := InputRecording.load_from(_replay_file)
	var rc := _controller()
	if rec == null or rc == null:
		return false
	var daily := rec.mode == "daily"
	var pressure := 0 if daily else rec.pressure
	if _panel != null:
		if _panel.daily != daily:
			_panel.toggle_daily()
		if not daily and not _panel.set_pressure(pressure):
			EventBus.run_options_changed.emit(pressure, false)
	else:
		EventBus.run_options_changed.emit(pressure, daily)
	rc.replay_recording = rec
	if is_open():
		overlay.hide_page()
	StageCampaign.arm(1)
	EventBus.start_requested.emit(rec.seed_value)
	return true


func quit_to_title() -> void:
	save_snapshot()
	if get_tree() != null:
		get_tree().paused = false
	EventBus.pause_toggled.emit(false)
	var rc := _controller()
	if rc != null:
		rc.return_to_title()
	_playing = false
	if minimap_view != null:
		minimap_view.active = false
	_refresh_title_buttons()


func has_snapshot() -> bool:
	return FileAccess.file_exists(_snapshot_file)


func has_replay() -> bool:
	return FileAccess.file_exists(_replay_file)


func set_telemetry(on: bool) -> void:
	telemetry_opt_in = on
	_save_prefs()


func note_input_frame() -> void:
	if _recording == null:
		return
	var bits := 0
	bits = _bit(bits, "up", "move_up")
	bits = _bit(bits, "down", "move_down")
	bits = _bit(bits, "left", "move_left")
	bits = _bit(bits, "right", "move_right")
	bits = _bit(bits, "fire", "fire")
	bits = _bit(bits, "pick", "power")
	bits = _bit(bits, "focus", "focus")
	if Input.is_action_just_pressed("overdrive"):
		bits |= int(InputRecording.BTN["overdrive"])
	var aim := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_recording.record(bits, aim)


func flush_bestiary() -> void:
	if _in_training():
		return
	if _bestiary_dirty:
		bestiary.save(_bestiary_file)
		_bestiary_dirty = false


func save_hints() -> void:
	if _in_training():
		return
	var file := FileAccess.open(_hint_file, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(hints.to_dict()))
	file.close()


func enemy_label(id: String) -> String:
	if _enemy_names.has(id):
		return String(_enemy_names[id])
	var label := id
	var path := "res://data/enemies/%s.tres" % id
	if ResourceLoader.exists(path):
		var def := load(path) as EnemyDef
		if def != null and def.display_name != "":
			label = def.display_name
	_enemy_names[id] = label
	return label


func enemy_total() -> int:
	if _enemy_total >= 0:
		return _enemy_total
	_enemy_total = 0
	var dir := DirAccess.open("res://data/enemies")
	if dir == null:
		return 0
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name.ends_with(".tres"):
			_enemy_total += 1
		file_name = dir.get_next()
	dir.list_dir_end()
	return _enemy_total


func _process(_dt: float) -> void:
	if menu_root == null or not is_instance_valid(menu_root):
		return
	var show := title_screen != null and is_instance_valid(title_screen) and title_screen.visible and not is_open()
	menu_root.visible = show and title_screen.intro == null \
		and not title_screen.stage_select.is_open() and not title_screen.how_to.visible


func _physics_process(_dt: float) -> void:
	var show_map := _playing and get_tree() != null and not get_tree().paused and not is_open() and not _film
	if not _playing or (get_tree() != null and get_tree().paused):
		if minimap_view != null:
			minimap_view.active = false
		return
	_run_ticks += 1
	if _hint_hold != "":
		var pending := _hint_hold
		_hint_hold = ""
		_notify(pending)
	_scan_deflectable()
	_scan_field_hints()
	if _recording != null:
		note_input_frame()
	_sync_minimap()
	if minimap_view != null:
		minimap_view.player_pos = _player_pos
		minimap_view.active = show_map


func _on_run_started(seed: int) -> void:
	_run_seed = seed
	_run_ticks = 0
	if _in_training():
		_recording = null
		return
	_finish_recording()
	_deaths = 0
	_shield_hits = 0
	_map_ready = false
	if _resuming:
		_resuming = false
	else:
		_delete_snapshot()
	_replaying = _intent_is_replay()
	if _allow_record() and not _replaying:
		var mode := "normal"
		var pressure := 0
		var rc := _controller()
		if rc != null:
			if rc.options.is_daily():
				mode = "daily"
			elif rc.options.effective_pressure() > 0:
				mode = "pressure"
				pressure = rc.options.effective_pressure()
		_recording = InputRecording.new(seed, mode, pressure)


func _on_run_ended(won: bool, stats: Dictionary) -> void:
	if _in_training():
		_playing = false
		_recording = null
		return
	_playing = false
	if minimap_view != null:
		minimap_view.active = false
	last_duration_s = float(_run_ticks) / 60.0
	last_stats = stats.duplicate(true)
	_finish_recording()
	flush_bestiary()
	_remember_run(won, stats)
	if telemetry_opt_in and not _suppress_chrome():
		telemetry.save_csv(_telemetry_file)
	_delete_snapshot()
	_apply_speed()
	_refresh_title_buttons()


func _reload_history() -> void:
	history = RunHistory.new()
	history.load(_history_path())


## The run controller owns the history file. A title with no controller falls
## back to the static override resolved at bind time.
func _history_path() -> String:
	var rc := _controller()
	if rc != null and rc.history_path != "":
		return rc.history_path
	if _history_file != "":
		return _history_file
	return RunHistory.DEFAULT_PATH


func _remember_run(won: bool, stats: Dictionary) -> void:
	last_rank = -1
	if _suppress_chrome():
		return
	var rc := _controller()
	if rc != null and rc.autoplay:
		return
	var mode := String(stats.get("mode", "normal"))
	if mode.is_empty():
		mode = "normal"
	# RunController._append_history is the only writer. This reloads that file.
	_reload_history()
	# A continue resets the score and takes the run off the board.
	# Story and Easy are casual: they are stored on the run, and they do
	# not enter the ranked or daily tables.
	var difficulty := String(stats.get("difficulty", DifficultyLevel.id_name(DifficultyLevel.Id.NORMAL)))
	if bool(stats.get("unranked", false)) or not DifficultyLevel.ranked(DifficultyLevel.from_name(difficulty)):
		last_rank = -1
		return
	last_rank = leaderboard.submit(mode, {
		"score": int(stats.get("score", 0)),
		"seed": int(stats.get("seed", 0)),
		"depth": int(stats.get("sector", 0)),
		"timestamp": int(Time.get_unix_time_from_system()),
		"name": pilot_name,
		"difficulty": difficulty,
	})
	leaderboard.save_json(_board_file)


func _on_state(state_name: String) -> void:
	_playing = state_name == "playing"
	if not _playing and minimap_view != null:
		minimap_view.active = false
	_apply_speed()
	if state_name == "title":
		_refresh_title_buttons()


func _on_pause(paused: bool) -> void:
	if paused and _playing:
		save_snapshot()
	_apply_speed()
	if minimap_view != null and paused:
		minimap_view.active = false


func _on_sector_started(index: int, _total: int, _stage_name: String) -> void:
	_sector = index
	_telemetry(RunTelemetry.KIND_SECTOR_START, {})


func _on_sector_cleared(index: int) -> void:
	_telemetry(RunTelemetry.KIND_SECTOR_END, {})
	_sector = index


func _on_enemy_damaged(id: StringName, _at: Vector2) -> void:
	if _in_training():
		return
	if bestiary.seen(id, _sector):
		_bestiary_dirty = true
		flush_bestiary()


func _on_enemy_destroyed(id: StringName, _at: Vector2, _points: int) -> void:
	if _in_training():
		return
	bestiary.killed(id)
	_bestiary_dirty = true
	_telemetry(RunTelemetry.KIND_KILL, {"count": 1})


func _notify(event: String) -> void:
	if _suppress_chrome() or not hints.enabled or _in_tutorial() or _in_training():
		return
	var hint := hints.notify(event, float(_run_ticks) / 60.0)
	if hint.is_empty():
		if _HINT_RETRY.has(event) and not _hint_seen(event):
			_hint_hold = event
		return
	_hint_hold = ""
	var id := String(hint.get("id", ""))
	var text := loc_key("hint." + id)
	if text == "hint." + id:
		text = String(hint.get("text", ""))
	if id == "parry":
		text = "Parry with {parry}. Shots in reach are cancelled. %s reflect." % TutorialCatalog.reflect_list()
	elif id == "weapon_mod" and _mod_slot != null:
		text = TutorialCatalog.mod_hint(_mod_slot)
	if text.contains("{"):
		text = InputGlyphs.format(text)
	last_hint = text
	var hud := _hud()
	if hud != null:
		hud.show_hint(text)
	var rc := _controller()
	if rc != null and jit.beat_allowed(rc.autoplay, rc.film_mode, _replaying):
		jit.start_beat()
		_apply_speed()
	save_hints()


func _on_power_bar(slots: Array, _levels: Dictionary, cursor: int, _labels: PackedStringArray) -> void:
	if cursor < 0 or cursor >= slots.size():
		return
	var slot: PowerSlotDef = slots[cursor] as PowerSlotDef
	if slot == null:
		return
	var event := TutorialCatalog.slot_event(slot)
	if event == "first_mod":
		_mod_slot = slot
	if event != "":
		_notify(event)


func _scan_deflectable() -> void:
	if _in_tutorial() or hints.seen_ids().has("parry"):
		return
	var rc := _controller()
	if rc == null or rc.world == null or rc.world.player == null or not rc.world.running:
		return
	if rc.world.bullets == null:
		return
	var pool: BulletPool = rc.world.bullets.pools[BulletField.Team.ENEMY]
	var origin := rc.world.player.position
	for i in pool.count:
		if pool.pos[i].distance_squared_to(origin) <= TutorialCatalog.DEFLECT_TIP_RADIUS_SQ:
			_notify("first_deflectable")
			return


func _hint_seen(event: String) -> bool:
	for hint: Dictionary in HintScheduler.HINTS:
		if String(hint.get("trigger", "")) != event:
			continue
		return hints.seen_ids().has(String(hint.get("id", "")))
	return true


func _in_tutorial() -> bool:
	var rc := _controller()
	return rc != null and rc.tutorial != null and rc.tutorial.running


func _in_training() -> bool:
	var rc := _controller()
	return rc != null and rc.training_session


func _input(event: InputEvent) -> void:
	InputGlyphs.note_event(event)


func _telemetry(kind: String, data: Dictionary) -> void:
	if not telemetry_opt_in or _suppress_chrome() or _in_training():
		return
	telemetry.record(kind, _sector, float(_run_ticks) / 60.0, data)


func _sync_minimap() -> void:
	var rc := _controller()
	if rc == null or rc.world == null:
		return
	var ctx := rc.world.ctx
	if not _map_ready:
		minimap.configure(ctx.bounds, Vector2i(16, 9))
		_map_ready = true
	var markers: Array = []
	for enemy in ctx.enemies:
		if enemy == null or not is_instance_valid(enemy) or enemy.dead:
			continue
		var kind := "elite" if EnemyFactory.is_elite(enemy) else "enemy"
		markers.append({"id": String(enemy.entity_id), "pos": enemy.global_position, "kind": kind})
	if rc.world.boss != null and is_instance_valid(rc.world.boss) and not rc.world.boss.dead:
		markers.append({"id": "boss", "pos": rc.world.boss.global_position, "kind": "boss"})
	if rc.world.mid_boss != null and is_instance_valid(rc.world.mid_boss) and not rc.world.mid_boss.dead:
		markers.append({"id": "mid_boss", "pos": rc.world.mid_boss.global_position, "kind": "elite"})
	minimap.set_markers(markers)
	_player_pos = ctx.player_pos
	minimap.reveal(_player_pos, 220.0)


func _apply_seed_desc(desc: Dictionary, panel: RunOptionsPanel) -> void:
	var mode := String(desc.get("mode", "normal"))
	var pressure := int(desc.get("pressure", 0))
	var daily := mode == "daily"
	if not daily and mode != "pressure":
		pressure = 0
	if panel == null:
		EventBus.run_options_changed.emit(0 if daily else pressure, daily)
		return
	if panel.daily != daily:
		panel.toggle_daily()
	if daily:
		return
	if not panel.set_pressure(pressure):
		EventBus.run_options_changed.emit(pressure, false)


func _menu_button(key: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = loc_key(key)
	_clip_menu_button(button)
	button.pressed.connect(handler)
	menu_root.add_child(button)
	return button


func _clip_menu_button(button: Button) -> void:
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _chain_focus(start: Button, buttons: Array[Button], name_field: LineEdit) -> void:
	if buttons.is_empty() or start == null or name_field == null:
		return
	start.focus_neighbor_right = buttons[0].get_path()
	buttons[0].focus_neighbor_left = start.get_path()
	# S and LB open stage select, same as [ ] and L. Right from START RUN stays
	# on the meta menu so that existing focus chain is unchanged.
	var stages: Button = title_screen.stages_button if title_screen != null else null
	if stages != null and is_instance_valid(stages):
		stages.focus_neighbor_left = start.get_path()
		stages.focus_neighbor_right = buttons[0].get_path()
	for i in buttons.size():
		if i > 0:
			buttons[i].focus_neighbor_top = buttons[i - 1].get_path()
			buttons[i - 1].focus_neighbor_bottom = buttons[i].get_path()
	buttons[buttons.size() - 1].focus_neighbor_bottom = name_field.get_path()
	name_field.focus_neighbor_top = buttons[buttons.size() - 1].get_path()


func _visible_menu_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for button in _menu_buttons:
		if button.visible:
			button.focus_mode = Control.FOCUS_ALL
			out.append(button)
		else:
			button.focus_mode = Control.FOCUS_NONE
	return out


func _refresh_title_buttons() -> void:
	if continue_button != null:
		continue_button.visible = has_snapshot()
	if replay_button != null:
		replay_button.visible = has_replay()
	if weekly_button != null:
		weekly_button.text = loc_key("meta.weekly", {"week": String(weekly_info().get("week", ""))})
	if loadout_button != null:
		loadout_button.text = loadout_label()
	if title_screen != null and is_instance_valid(title_screen) and name_edit != null:
		_chain_focus(title_screen.start_button, _visible_menu_buttons(), name_edit)


func _on_pilot_name(text: String) -> void:
	pilot_name = LocalLeaderboard.sanitise_name(text)
	_save_prefs()


func _finish_recording() -> void:
	if _recording != null and _recording.frame_count() > 0:
		_recording.save_to(_replay_file)
	_recording = null


func _delete_snapshot() -> void:
	if _in_training():
		return
	if FileAccess.file_exists(_snapshot_file):
		DirAccess.remove_absolute(_snapshot_file)


func _scan_field_hints() -> void:
	if _in_tutorial():
		return
	var rc := _controller()
	if rc == null or rc.world == null:
		return
	for event in JitHints.scan(rc.world):
		_notify(event)
	if jit.beat_left > 0.0:
		var scale := Engine.time_scale if Engine.time_scale > 0.0 else 1.0
		if jit.tick((1.0 / 60.0) / scale):
			_apply_speed()


func _allow_record() -> bool:
	if _suppress_chrome():
		return false
	if DisplayServer.get_name() == "headless" and not record_in_headless:
		return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if StageSelectScreen.is_blocking():
		return
	if title_screen == null or not is_instance_valid(title_screen) or not title_screen.visible or is_open():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_L:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	cycle_loadout(1)
	get_viewport().set_input_as_handled()


func _suppress_chrome() -> bool:
	return bool(_cli.get("autoplay", false)) or bool(_cli.get("film", false))


func _intent_is_replay() -> bool:
	var rc := _controller()
	if rc == null or rc.world == null or rc.world.controller == null:
		return false
	return rc.world.controller.intent_source is ReplayIntent


func _controller() -> RunController:
	var ui := get_parent()
	if ui == null:
		return null
	var main := ui.get_parent()
	if main == null:
		return null
	return main.get_node_or_null("RunController") as RunController


func _hud() -> Hud:
	var ui := get_parent()
	if ui == null:
		return null
	return ui.get_node_or_null("Hud") as Hud


func _bit(bits: int, name: String, action: String) -> int:
	if Input.is_action_pressed(action):
		return bits | int(InputRecording.BTN[name])
	return bits


func _on_access_changed() -> void:
	access.save(_access_file)
	_tint_palette()
	_apply_hud()
	_apply_speed()


func _on_level_changed(_id: StringName, _display_name: String) -> void:
	if access.colorblind_mode == 0 and not access.high_contrast_bullets:
		_palette_base.clear()
		return
	_palette_base = _read_palette()
	_tint_palette()


func _tint_palette() -> void:
	if _palette_base.is_empty():
		_palette_base = _read_palette()
	if access.colorblind_mode == 0 and not access.high_contrast_bullets:
		_write_palette(_palette_base)
		return
	var tinted: Dictionary = {}
	for key_v in _palette_base.keys():
		var key := String(key_v)
		var color := _palette_base[key] as Color
		if access.colorblind_mode != 0:
			color = AccessibilityOptions.remap_color(color, access.colorblind_mode)
		if access.high_contrast_bullets and _bullet_key(key):
			color = AccessibilityOptions.contrast_bullet_color(color, true)
		tinted[key] = color
	_write_palette(tinted)


func _bullet_key(key: String) -> bool:
	return key in ["PLAYER_BULLET", "LASER", "MISSILE", "ENEMY_BULLET", "ENEMY_BULLET_ALT"]


func _read_palette() -> Dictionary:
	return {
		"BG": Palette.BG, "PLAYER": Palette.PLAYER, "PLAYER_ACCENT": Palette.PLAYER_ACCENT,
		"OPTION": Palette.OPTION, "PLAYER_BULLET": Palette.PLAYER_BULLET, "LASER": Palette.LASER,
		"MISSILE": Palette.MISSILE, "ENEMY": Palette.ENEMY, "ENEMY_ALT": Palette.ENEMY_ALT,
		"ENEMY_BULLET": Palette.ENEMY_BULLET, "ENEMY_BULLET_ALT": Palette.ENEMY_BULLET_ALT,
		"BOSS": Palette.BOSS, "CORE": Palette.CORE, "CAPSULE": Palette.CAPSULE,
		"SHIELD": Palette.SHIELD, "GOLD": Palette.GOLD, "DANGER": Palette.DANGER,
		"TEXT": Palette.TEXT, "TEXT_DIM": Palette.TEXT_DIM,
	}


func _write_palette(colors: Dictionary) -> void:
	Palette.BG = colors["BG"] as Color
	Palette.PLAYER = colors["PLAYER"] as Color
	Palette.PLAYER_ACCENT = colors["PLAYER_ACCENT"] as Color
	Palette.OPTION = colors["OPTION"] as Color
	Palette.PLAYER_BULLET = colors["PLAYER_BULLET"] as Color
	Palette.LASER = colors["LASER"] as Color
	Palette.MISSILE = colors["MISSILE"] as Color
	Palette.ENEMY = colors["ENEMY"] as Color
	Palette.ENEMY_ALT = colors["ENEMY_ALT"] as Color
	Palette.ENEMY_BULLET = colors["ENEMY_BULLET"] as Color
	Palette.ENEMY_BULLET_ALT = colors["ENEMY_BULLET_ALT"] as Color
	Palette.BOSS = colors["BOSS"] as Color
	Palette.CORE = colors["CORE"] as Color
	Palette.CAPSULE = colors["CAPSULE"] as Color
	Palette.SHIELD = colors["SHIELD"] as Color
	Palette.GOLD = colors["GOLD"] as Color
	Palette.DANGER = colors["DANGER"] as Color
	Palette.TEXT = colors["TEXT"] as Color
	Palette.TEXT_DIM = colors["TEXT_DIM"] as Color


func _apply_hud() -> void:
	var hud := _hud()
	if hud == null:
		return
	hud.scale = Vector2.ONE * (1.12 if access.large_hud else 1.0)


func _apply_speed() -> void:
	var want := 1.0
	if _playing and (get_tree() == null or not get_tree().paused):
		want = access.game_speed * jit.scale()
	if is_equal_approx(want, 1.0) and not _speed_applied:
		return
	Engine.time_scale = want
	_speed_applied = not is_equal_approx(want, 1.0)


func _load_hints() -> void:
	if not FileAccess.file_exists(_hint_file):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_hint_file))
	if parsed is Dictionary:
		hints = HintScheduler.from_dict(parsed)


func _load_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_prefs_file) != OK:
		return
	pilot_name = LocalLeaderboard.sanitise_name(String(cfg.get_value("meta", "pilot_name", pilot_name)))
	telemetry_opt_in = bool(cfg.get_value("meta", "telemetry", false))


func _save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "pilot_name", pilot_name)
	cfg.set_value("meta", "telemetry", telemetry_opt_in)
	cfg.save(_prefs_file)
