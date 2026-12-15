class_name EndScreen
extends Control
## Win / lose summary with retry (same seed) and new run, plus the meta
## line: the run's mode (Normal / Pressure N / Daily date), a NEW BEST! flair
## when new_best fired for this run, and fusions discovered this run.

## How many past runs the results screen lists.
const HISTORY_LIMIT := 3
const HISTORY_FONT_SIZE := 16
const ACHIEVEMENT_FONT_SIZE := 18
## One "ACHIEVEMENT:" line each, up to this many. Longer unlock lists wrap as a
## single sentence so a full codex still fits the card.
const ACHIEVEMENT_INLINE_MAX := 3
## Body type never goes below this while squeezing the card into the viewport.
const BODY_FONT_MIN := 13
## Gap between the combat column and the meta column.
const COLUMN_GAP := 22
## The card stays this far inside the viewport, and never wider than this.
const CARD_EDGE := 16.0
const CARD_MAX_WIDTH := 1180.0
## The headline rows the Stats block owns. The Detail block ("RUN STATS") lists
## only the rows outside this set, so each stat appears exactly once.
const STATS_KEYS := ["score", "kills", "max_chain", "grazes", "capsules", "seed"]
## Detail-line label for the career best read from the shell's history log.
const BEST_LABEL := "Best"
## Kept for the height-budget helper. The results card no longer scrolls: type
## and column width shrink until the whole card sits inside the viewport.
const PANEL_MAX_FRAC := 0.92
## Floor used by scroll_max_height when the header already eats the budget.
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
@onready var columns: HBoxContainer = %Columns
@onready var meta_box: VBoxContainer = %Meta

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
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_box.add_child(detail)
	meta_box.move_child(detail, 0)
	share = LineEdit.new()
	share.name = "ShareCode"
	share.editable = false
	share.focus_mode = Control.FOCUS_ALL
	share.placeholder_text = MetaShell.loc_key("meta.share")
	share.visible = false
	meta_box.add_child(share)
	meta_box.move_child(share, 1)
	retry_button.pressed.connect(func() -> void: EventBus.start_requested.emit(_seed))
	new_button.pressed.connect(func() -> void: EventBus.restart_requested.emit())
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.new_best.connect(func(_score: int, _mode: String) -> void: _show_new_best())
	EventBus.state_changed.connect(func(s: String) -> void:
		if s != "ended":
			visible = false)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = false
	get_viewport().size_changed.connect(_fit_panel)
	_fit_panel.call_deferred()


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
		var previous := int(stats.get("previous_best", 0))
		if previous > 0 and not bool(stats.get("unranked", false)):
			lines.append("Previous mode best  %s  (%+d)" % [RunStatsModel.format_score(previous), int(stats.get("score", 0)) - previous])
	if stats.has("volleys"):
		lines.append("Volleys  %d   ·   Cancels  %d" % [stats["volleys"], stats.get("cancels", 0)])
	stats_label.text = "\n".join(lines)
	var ups: Array = stats.get("upgrades", [])
	mods_label.text = "Upgrades: " + (", ".join(ups) if not ups.is_empty() else "none")
	if stats.has("build_lines"):
		mods_label.text = "FINAL BUILD\n" + "\n".join(stats["build_lines"])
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
	_fit_panel()
	visible = true
	_fit_panel.call_deferred()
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
	_fit_panel.call_deferred()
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
	if meta_box == null:
		return
	var label := Label.new()
	label.name = "Achievements"
	label.text = _achievement_text(ids)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Palette.GOLD)
	label.add_theme_font_size_override("font_size", ACHIEVEMENT_FONT_SIZE)
	meta_box.add_child(label)
	meta_box.move_child(label, discoveries_label.get_index() + 1)
	_achievements_label = label


## One unlock keeps the "ACHIEVEMENT:" line the tests read. A longer list wraps
## as one sentence so every name is on the card without a column of banners.
func _achievement_text(ids: Array) -> String:
	AchievementDefs.add_strings(MetaShell.strings())
	if ids.size() > ACHIEVEMENT_INLINE_MAX:
		var names := PackedStringArray()
		for id: Variant in ids:
			names.append(MetaShell.loc_key(AchievementDefs.title_key(str(id))))
		return "Achievements  " + ", ".join(names)
	var lines := PackedStringArray()
	for id: Variant in ids:
		lines.append("ACHIEVEMENT: " + MetaShell.loc_key(AchievementDefs.title_key(str(id))))
	return "\n".join(lines)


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
	_fit_panel()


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


## Shrink type and column width until the card's minimum size sits inside the
## viewport. Scrolling stays off, so a line that does not fit is a smaller line,
## not a line you have to scroll to.
func _fit_panel() -> void:
	if not is_inside_tree() or panel == null or stats_label == null:
		return
	var vp := get_viewport_rect().size
	if vp.x < 64.0 or vp.y < 64.0:
		return
	var body := _body_font_for(vp.y)
	var title_size := _title_font_for(vp.y)
	var spacing := _line_spacing_for(vp.y)
	for _step in 14:
		_apply_metrics(body, title_size, spacing, vp)
		var min_size := panel.get_combined_minimum_size()
		var fits := min_size.x <= vp.x - 8.0 and min_size.y <= vp.y - 8.0
		if fits:
			return
		if min_size.y > vp.y - 8.0 and title_size > 34:
			title_size -= 4
		elif body > BODY_FONT_MIN:
			body -= 1
			spacing = mini(spacing, -2)
		else:
			return


func _body_font_for(height: float) -> int:
	if height >= 1040.0:
		return 20
	if height >= 860.0:
		return 18
	return 16


func _title_font_for(height: float) -> int:
	if height >= 1040.0:
		return 52
	if height >= 860.0:
		return 48
	return 42


func _line_spacing_for(height: float) -> int:
	if height >= 1040.0:
		return 0
	if height >= 860.0:
		return -1
	return -2


func _apply_metrics(body: int, title_size: int, spacing: int, vp: Vector2) -> void:
	var vbox := title.get_parent() as VBoxContainer
	if vbox != null:
		vbox.add_theme_constant_override("separation", (6 if vp.y < 860.0 else 10))
	columns.add_theme_constant_override("separation", COLUMN_GAP)
	title.add_theme_font_size_override("font_size", title_size)
	subtitle.add_theme_font_size_override("font_size", (18 if vp.y < 860.0 else 22))
	new_best_label.add_theme_font_size_override("font_size", (26 if vp.y < 860.0 else 30))
	var button_size := 20 if body >= 16 else 16
	retry_button.add_theme_font_size_override("font_size", button_size)
	new_button.add_theme_font_size_override("font_size", button_size)
	var pad := _panel_side_margin()
	var inner := minf(vp.x - CARD_EDGE * 2.0, CARD_MAX_WIDTH) - pad
	inner = maxf(inner, 480.0)
	var gap := float(COLUMN_GAP)
	var left_cap := maxf(240.0, floorf((inner - gap) * 0.58))
	var right_cap := maxf(220.0, inner - gap - left_cap)
	var left_w := clampf(_widest_line(stats_label, body) + 28.0, 260.0, left_cap)
	var right_w := clampf(_meta_natural_width(body) + 28.0, 240.0, right_cap)
	if left_w + right_w + gap + pad > vp.x - 8.0:
		left_w = left_cap
		right_w = right_cap
	var left := stats_label.get_parent() as Control
	if left != null:
		left.custom_minimum_size.x = left_w
	meta_box.custom_minimum_size.x = right_w
	_style_label(stats_label, body, spacing, left_w)
	if detail != null:
		_style_label(detail, body, spacing, right_w)
	_style_label(mods_label, body, spacing, right_w)
	_style_label(discoveries_label, body, spacing, right_w)
	_style_control(share, body, right_w)
	if _achievements_label != null and is_instance_valid(_achievements_label):
		_style_label(_achievements_label, body, spacing, right_w)
		_achievements_label.add_theme_color_override("font_color", Palette.GOLD)
	_style_history(body, spacing, right_w)


func _style_label(label: Label, body: int, spacing: int, width: float) -> void:
	label.custom_minimum_size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", body)
	label.add_theme_constant_override("line_spacing", spacing)


func _style_control(node: Control, body: int, width: float) -> void:
	if node == null:
		return
	node.custom_minimum_size.x = width
	node.add_theme_font_size_override("font_size", body)


func _style_history(body: int, spacing: int, width: float) -> void:
	if _history_box == null or not is_instance_valid(_history_box):
		return
	_history_box.custom_minimum_size.x = width
	var font_size := maxi(body - 1, BODY_FONT_MIN)
	for child in _history_box.get_children():
		var label := child as Label
		if label == null:
			continue
		_style_label(label, font_size, spacing, width)
		label.add_theme_color_override("font_color", Palette.TEXT_DIM)


func _panel_side_margin() -> float:
	var style := panel.get_theme_stylebox("panel")
	if style == null:
		return 32.0
	return style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)


func _widest_line(label: Label, font_size: int) -> float:
	if label == null or label.text.is_empty():
		return 0.0
	var font := label.get_theme_font("font")
	if font == null:
		return 0.0
	var widest := 0.0
	for line in label.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest


func _meta_natural_width(font_size: int) -> float:
	var widest := 0.0
	if detail != null:
		widest = maxf(widest, _widest_line(detail, font_size))
	widest = maxf(widest, _widest_line(mods_label, font_size))
	widest = maxf(widest, _widest_line(discoveries_label, font_size))
	if _achievements_label != null and is_instance_valid(_achievements_label):
		widest = maxf(widest, _widest_line(_achievements_label, font_size))
	if share != null and share.visible:
		var font := share.get_theme_font("font")
		if font != null:
			widest = maxf(widest, font.get_string_size(share.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 48.0)
	if _history_box != null and is_instance_valid(_history_box):
		for child in _history_box.get_children():
			var label := child as Label
			if label != null:
				widest = maxf(widest, _widest_line(label, maxi(font_size - 1, BODY_FONT_MIN)))
	return widest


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
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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


## Past runs sit in the meta column, under achievements. An empty log never
## creates the box, so the column's child count stays put.
func _ensure_history_box() -> VBoxContainer:
	if _history_box != null and is_instance_valid(_history_box):
		return _history_box
	if meta_box == null:
		return null
	_history_box = VBoxContainer.new()
	_history_box.name = "History"
	meta_box.add_child(_history_box)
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
