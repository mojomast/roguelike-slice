class_name EndScreen
extends Control
## Win / lose summary with retry (same seed) and new run, plus the meta
## line: the run's mode (Normal / Pressure N / Daily date), a NEW BEST! flair
## when new_best fired for this run, and fusions discovered this run.

## How many past runs the results screen lists.
const HISTORY_LIMIT := 3
const HISTORY_FONT_SIZE := 16
const ACHIEVEMENT_FONT_SIZE := 18
const ACHIEVEMENT_WIDTH := 600.0
## The headline rows the Stats block owns. The Detail block ("RUN STATS") lists
## only the rows outside this set, so each stat appears exactly once.
const STATS_KEYS := ["score", "kills", "max_chain", "grazes", "capsules", "seed"]
## Detail-line label for the career best read from the shell's history log.
const BEST_LABEL := "Best"
## The panel never claims more than this fraction of the viewport height; every
## pixel left over after the fixed header/buttons feeds the scrolling content.
const PANEL_MAX_FRAC := 0.92
## The scroll area keeps at least this many pixels even in a tiny viewport, so
## the panel can never collapse the content to nothing.
const MIN_SCROLL_PX := 120

@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var stats_label: Label = %Stats
@onready var mods_label: Label = %Mods
@onready var retry_button: Button = %RetryButton
@onready var new_button: Button = %NewButton
@onready var panel: Control = %Panel
@onready var mode_label: Label = %Mode
@onready var new_best_label: Label = %NewBest
@onready var discoveries_label: Label = %Discoveries
@onready var scroll: ScrollContainer = %Scroll

## Optional injected history; when null the screen loads `history_path`.
var history: RunHistory = null
var history_path: String = RunHistory.DEFAULT_PATH
var achievement_tracker: AchievementTracker = null

var _seed := 0
## ACH-1 tally, shown on the results screen only when blood was spilled.
var _gore: GoreStats
var _history_box: VBoxContainer = null
var _achievements_label: Label = null
var detail: Label
var share: LineEdit


func _ready() -> void:
	visible = false
	_gore = GoreStats.new()
	_gore.name = "GoreStats"
	add_child(_gore)
	detail = Label.new()
	detail.name = "Detail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.get_parent().add_child(detail)
	stats_label.get_parent().move_child(detail, stats_label.get_index() + 1)
	share = LineEdit.new()
	share.name = "ShareCode"
	share.editable = false
	share.focus_mode = Control.FOCUS_ALL
	share.placeholder_text = MetaShell.loc_key("meta.share")
	share.visible = false
	stats_label.get_parent().add_child(share)
	stats_label.get_parent().move_child(share, detail.get_index() + 1)
	retry_button.pressed.connect(func() -> void: EventBus.start_requested.emit(_seed))
	new_button.pressed.connect(func() -> void: EventBus.restart_requested.emit())
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.new_best.connect(func(_score: int, _mode: String) -> void: _show_new_best())
	EventBus.state_changed.connect(func(s: String) -> void:
		if s != "ended":
			visible = false)
	get_viewport().size_changed.connect(_update_scroll_height)
	_update_scroll_height.call_deferred()


func _on_run_ended(won: bool, stats: Dictionary) -> void:
	_seed = stats.get("seed", 0)
	title.text = "MISSION COMPLETE" if won else "GAME OVER"
	title.add_theme_color_override("font_color", Palette.GOLD if won else Palette.DANGER)
	subtitle.text = "All %d sectors cleared." % stats.total_sectors if won else \
		"Shot down in sector %d of %d." % [stats.sector, stats.total_sectors]
	# Stats keeps the legacy core lines the read-only tests read off %Stats;
	# Detail lists the remaining rows so no stat is shown twice.
	var summary_view := stats.duplicate()
	var gore := _gore.summary()
	for key in gore:
		summary_view[key] = gore[key]
	var detail_keys := PackedStringArray()
	for row in RunStatsModel.build_rows(summary_view, STATS_KEYS):
		detail_keys.append(String(row.get("key", "")))
	var lines := summary_lines(summary_view, detail_keys)
	if not _read_only_run():
		lines.append("GRADE: " + grade_letter(stats))
	stats_label.text = "\n".join(lines)
	var ups: Array = stats.get("upgrades", [])
	mods_label.text = "Upgrades: " + (", ".join(ups) if not ups.is_empty() else "none")
	mode_label.text = str(stats.get("mode_label", "Normal")).to_upper()
	new_best_label.visible = false
	if bool(stats.get("new_best", false)):
		_show_new_best()
	var found: Array = stats.get("discovered", [])
	discoveries_label.visible = not found.is_empty()
	discoveries_label.text = "New fusions discovered: " + ", ".join(found)
	_show_achievements(_evaluate_achievements(won, stats))
	_refresh_history()
	# Rank and the share code are filled by the shell on this same signal.
	_fill_detail.call_deferred(stats)
	visible = true
	_update_scroll_height.call_deferred()
	modulate.a = 0.0
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.3)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_new_best() -> void:
	if new_best_label.visible:
		return
	new_best_label.visible = true
	_update_scroll_height.call_deferred()
	new_best_label.pivot_offset = new_best_label.size * 0.5
	var tw := new_best_label.create_tween().set_loops(3)
	tw.tween_property(new_best_label, "scale", Vector2(1.15, 1.15), 0.18).from(Vector2.ONE)
	tw.tween_property(new_best_label, "scale", Vector2.ONE, 0.18)


## The sector letter for the run's stats. Existing keys are mapped onto the
## grader's inputs; inputs the run never tracks stay at the grader's documented
## neutral zero, so no new gameplay stats are added. Display only.
static func grade_letter(stats: Dictionary) -> String:
	var grade_stats := {
		"kills": int(stats.get("kills", 0)),
		"spawned": int(stats.get("spawned", 0)),
		"hits_taken": int(stats.get("hits_taken", stats.get("deaths", 0))),
		"time_s": float(stats.get("time_s", stats.get("duration_s", 0.0))),
		"par_time_s": float(stats.get("par_time_s", 0.0)),
		"medals": int(stats.get("medals", 0)),
		"medals_spawned": int(stats.get("medals_spawned", 0)),
	}
	return String(SectorGrade.grade(grade_stats)["letter"])


## The live RunController, when this screen is mounted under the main scene.
func _run_controller() -> RunController:
	var ui := get_parent()
	var main := ui.get_parent() if ui != null else null
	if main == null:
		return null
	return main.get_node_or_null("RunController") as RunController


## Bot and read-only runs suppress meta lines exactly like achievements do.
func _read_only_run() -> bool:
	var rc := _run_controller()
	return rc != null and (rc.autoplay or (rc.profile != null and rc.profile.read_only))


func _evaluate_achievements(won: bool, stats: Dictionary) -> Array:
	var tracker := _achievement_tracker()
	var rc := _run_controller()
	if rc != null:
		tracker.read_only = rc.autoplay or (rc.profile != null and rc.profile.read_only)
	var view := stats.duplicate()
	view["won"] = won
	return tracker.evaluate(view)


func _achievement_tracker() -> AchievementTracker:
	if achievement_tracker == null:
		achievement_tracker = AchievementTracker.new()
	return achievement_tracker


func _show_achievements(ids: Array) -> void:
	_clear_achievements()
	if ids.is_empty():
		return
	var parent := stats_label.get_parent()
	if parent == null:
		return
	AchievementDefs.add_strings(MetaShell.strings())
	var lines := PackedStringArray()
	for id: Variant in ids:
		lines.append("ACHIEVEMENT: " + MetaShell.loc_key(AchievementDefs.title_key(str(id))))
	var label := Label.new()
	label.name = "Achievements"
	label.text = "\n".join(lines)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = ACHIEVEMENT_WIDTH
	label.add_theme_color_override("font_color", Palette.GOLD)
	label.add_theme_font_size_override("font_size", ACHIEVEMENT_FONT_SIZE)
	parent.add_child(label)
	parent.move_child(label, discoveries_label.get_index() + 1)
	_achievements_label = label


func _clear_achievements() -> void:
	if _achievements_label == null or not is_instance_valid(_achievements_label):
		_achievements_label = null
		return
	var parent := _achievements_label.get_parent()
	if parent != null:
		parent.remove_child(_achievements_label)
	_achievements_label.free()
	_achievements_label = null


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner is LineEdit:
		return
	if event.is_action_pressed("restart"):
		EventBus.start_requested.emit(_seed)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm"):
		EventBus.restart_requested.emit()
		get_viewport().set_input_as_handled()


func _fill_detail(stats: Dictionary) -> void:
	var view: Dictionary = stats.duplicate()
	var shell := MetaShell.find_from(self)
	if shell != null and shell.last_duration_s > 0.0:
		view["duration_s"] = shell.last_duration_s
	var lines: PackedStringArray = []
	lines.append(MetaShell.loc_key("meta.run_stats"))
	for row in RunStatsModel.build_rows(view, STATS_KEYS):
		lines.append("%s  %s" % [String(row.get("label", "")), String(row.get("value", ""))])
	var code := ""
	if shell != null:
		if shell.last_rank > 0:
			lines.append(MetaShell.loc_key("meta.rank", {"rank": shell.last_rank}))
		var best := int(shell.history.summary(0).get("best_score", 0))
		if best > 0:
			lines.append("%s  %s" % [BEST_LABEL, RunStatsModel.format_score(best)])
		code = shell.code_for_stats(stats)
	detail.text = "\n".join(lines)
	share.text = code
	share.visible = code != ""


## Extra results lines for the blood level; empty when nothing was spilled.
static func gore_lines(summary: Dictionary) -> String:
	var litres: float = summary.get("blood_litres", 0.0)
	if litres <= 0.0:
		return ""
	return "\nBlood spilled  %.2f L\nGibs  %d" % [litres, int(summary.get("gibs", 0))]


## Height budget for the scrolling content. The panel may use at most
## `PANEL_MAX_FRAC` of the viewport; everything the fixed header and buttons
## already occupy comes off the top, with `MIN_SCROLL_PX` as a floor.
static func scroll_max_height(viewport_h: float, fixed_h: float) -> float:
	return maxf(MIN_SCROLL_PX, viewport_h * PANEL_MAX_FRAC - fixed_h)


## Stats text for the variable block, skipping any key that the Detail block
## (RunStatsModel.build_rows) already lists. Detail wins so the same number is
## never shown twice. Pass an empty `detail_keys` for the legacy full list.
static func summary_lines(stats: Dictionary, detail_keys: PackedStringArray) -> PackedStringArray:
	var lines := PackedStringArray()
	if stats.has("score") and not detail_keys.has("score"):
		lines.append("Score  %d" % int(stats.get("score", 0)))
	if stats.has("kills") and not detail_keys.has("kills"):
		lines.append("Kills  %d" % int(stats.get("kills", 0)))
	if stats.has("max_chain") and not detail_keys.has("max_chain"):
		lines.append("Best chain  %d" % int(stats.get("max_chain", 0)))
	if stats.has("grazes") and not detail_keys.has("grazes"):
		lines.append("Grazes  %d" % int(stats.get("grazes", 0)))
	if stats.has("capsules") and not detail_keys.has("capsules"):
		lines.append("Capsules  %d" % int(stats.get("capsules", 0)))
	if stats.has("seed") and not detail_keys.has("seed"):
		lines.append("Seed  %d" % int(stats.get("seed", 0)))
	var gore := gore_lines(stats)
	if not gore.is_empty():
		for line in gore.split("\n"):
			if not line.is_empty():
				lines.append(line)
	if stats.has("scrap") and not detail_keys.has("scrap"):
		lines.append("Scrap  %d" % int(stats.get("scrap", 0)))
	var relics := String(stats.get("relics", ""))
	if relics != "" and not detail_keys.has("relics"):
		lines.append("Relics  " + relics)
	var waves := int(stats.get("endless_waves", 0))
	if waves > 0 and not detail_keys.has("endless_waves"):
		lines.append("Endless waves  %d" % waves)
	if stats.has("checkpoint") and not detail_keys.has("checkpoint"):
		lines.append("Checkpoint  sector %d" % int(stats.get("checkpoint", 0)))
	var unlocked: Array = stats.get("unlocks", [])
	if not unlocked.is_empty() and not detail_keys.has("unlocks"):
		var unlock_names := PackedStringArray()
		for item in unlocked:
			unlock_names.append(str(item))
		lines.append("Unlocked  " + ", ".join(unlock_names))
	var objectives := String(stats.get("objectives", ""))
	if objectives != "" and not detail_keys.has("objectives"):
		lines.append("Side objectives  " + objectives)
	var bonus_pay := int(stats.get("bonus_payout", 0))
	if bonus_pay > 0 and not detail_keys.has("bonus_payout"):
		lines.append("Bonus stage  %d" % bonus_pay)
	var extra_lives := int(stats.get("extends", 0))
	if extra_lives > 0 and not detail_keys.has("extends"):
		lines.append("Extra lives  %d" % extra_lives)
	var continues_used := int(stats.get("continues_used", 0))
	if continues_used > 0 and not detail_keys.has("continues_used"):
		lines.append("Continues  %d" % continues_used)
	var difficulty_label := String(stats.get("difficulty_label", ""))
	if difficulty_label != "" and not detail_keys.has("difficulty"):
		lines.append("Difficulty  %s" % difficulty_label)
	if bool(stats.get("unranked", false)) and not detail_keys.has("unranked"):
		lines.append("Board  unranked")
	return lines


## Fit the scroll area between the fixed top block and the buttons. Called when
## a run ends and whenever the viewport is resized.
func _update_scroll_height() -> void:
	if not is_inside_tree() or scroll == null:
		return
	var viewport_h := get_viewport_rect().size.y
	scroll.custom_minimum_size.y = scroll_max_height(viewport_h, _fixed_height())


## Pixels the non-scrolling VBox children (title, mode, flair, subtitle,
## buttons), their separations and the panel's own margins need at minimum.
func _fixed_height() -> float:
	var vbox := title.get_parent() as VBoxContainer
	if vbox == null:
		return 0.0
	var separation := float(vbox.get_theme_constant("separation"))
	var total := 0.0
	var visible_children := 1
	for child in vbox.get_children():
		if child == scroll or not child is Control:
			continue
		var control := child as Control
		if not control.visible:
			continue
		total += control.get_combined_minimum_size().y
		visible_children += 1
	total += separation * float(maxi(0, visible_children - 1))
	var style := panel.get_theme_stylebox("panel")
	if style != null:
		total += style.get_margin(SIDE_TOP) + style.get_margin(SIDE_BOTTOM)
	return total


## Past runs beneath the stats, newest first. An empty history adds nothing at
## all, so the results screen looks exactly as it did without the feature.
func _refresh_history() -> void:
	var rows: Array = RunStatsModel.history_rows(_history().records(), HISTORY_LIMIT)
	if rows.is_empty():
		_clear_history()
		return
	var box := _ensure_history_box()
	if box == null:
		return
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	for row: Dictionary in rows:
		var label := Label.new()
		label.name = "HistoryRow%d" % box.get_child_count()
		label.text = _history_row_text(row)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", Palette.TEXT_DIM)
		label.add_theme_font_size_override("font_size", HISTORY_FONT_SIZE)
		box.add_child(label)


func _history() -> RunHistory:
	if history != null:
		return history
	var loaded := RunHistory.new()
	loaded.load(_resolved_history_path())
	return loaded


## The run controller is the writer. Read its file when this screen lives in
## the main scene; a standalone screen keeps its own path.
func _resolved_history_path() -> String:
	var ui := get_parent()
	var main := ui.get_parent() if ui != null else null
	if main != null:
		var rc := main.get_node_or_null("RunController") as RunController
		if rc != null and rc.history_path != "":
			return rc.history_path
	return history_path


## One history line as plain Label text: title, score, result, date.
static func _history_row_text(row: Dictionary) -> String:
	var parts: Array[String] = []
	for key in ["title", "score", "result", "when"]:
		var text := String(row.get(key, ""))
		if not text.is_empty():
			parts.append(text)
	return "  ".join(parts)


## Builds the history container in code under the existing stats column so the
## scene file stays untouched; it sits just above the buttons.
func _ensure_history_box() -> VBoxContainer:
	if _history_box != null and is_instance_valid(_history_box):
		return _history_box
	var parent := stats_label.get_parent()
	if parent == null:
		return null
	_history_box = VBoxContainer.new()
	_history_box.name = "History"
	parent.add_child(_history_box)
	var buttons := parent.get_node_or_null("Buttons")
	if buttons != null:
		parent.move_child(_history_box, buttons.get_index())
	return _history_box


func _clear_history() -> void:
	if _history_box == null or not is_instance_valid(_history_box):
		_history_box = null
		return
	for child in _history_box.get_children():
		_history_box.remove_child(child)
		child.queue_free()
	var parent := _history_box.get_parent()
	if parent != null:
		parent.remove_child(_history_box)
	_history_box.queue_free()
	_history_box = null
