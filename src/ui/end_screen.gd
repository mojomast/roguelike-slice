class_name EndScreen
extends Control
## Win / lose summary with retry (same seed) and new run, plus the meta
## line: the run's mode (Normal / Pressure N / Daily date), a NEW BEST! flair
## when new_best fired for this run, and fusions discovered this run.

## How many past runs the results screen lists.
const HISTORY_LIMIT := 3
const HISTORY_FONT_SIZE := 16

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

## Optional injected history; when null the screen loads `history_path`.
var history: RunHistory = null
var history_path: String = RunHistory.DEFAULT_PATH

var _seed := 0
## ACH-1 tally, shown on the results screen only when blood was spilled.
var _gore: GoreStats
var _history_box: VBoxContainer = null


func _ready() -> void:
	visible = false
	_gore = GoreStats.new()
	_gore.name = "GoreStats"
	add_child(_gore)
	retry_button.pressed.connect(func() -> void: EventBus.start_requested.emit(_seed))
	new_button.pressed.connect(func() -> void: EventBus.restart_requested.emit())
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.new_best.connect(func(_score: int, _mode: String) -> void: _show_new_best())
	EventBus.state_changed.connect(func(s: String) -> void:
		if s != "ended":
			visible = false)


func _on_run_ended(won: bool, stats: Dictionary) -> void:
	_seed = stats.get("seed", 0)
	title.text = "MISSION COMPLETE" if won else "GAME OVER"
	title.add_theme_color_override("font_color", Palette.GOLD if won else Palette.DANGER)
	subtitle.text = "All %d sectors cleared." % stats.total_sectors if won else \
		"Shot down in sector %d of %d." % [stats.sector, stats.total_sectors]
	stats_label.text = "Score  %d\nKills  %d\nBest chain  %d\nGrazes  %d\nCapsules  %d\nSeed  %d" % [
		stats.score, stats.kills, stats.max_chain, stats.grazes, stats.capsules, stats.seed]
	stats_label.text += gore_lines(_gore.summary())
	if stats.has("scrap"):
		stats_label.text += "\nScrap  %d" % int(stats.get("scrap", 0))
	var relic_line := String(stats.get("relics", ""))
	if relic_line != "":
		stats_label.text += "\nRelics  " + relic_line
	var waves := int(stats.get("endless_waves", 0))
	if waves > 0:
		stats_label.text += "\nEndless waves  %d" % waves
	if stats.has("checkpoint"):
		stats_label.text += "\nCheckpoint  sector %d" % int(stats.get("checkpoint", 0))
	var unlocked: Array = stats.get("unlocks", [])
	if not unlocked.is_empty():
		var unlock_names := PackedStringArray()
		for item in unlocked:
			unlock_names.append(str(item))
		stats_label.text += "\nUnlocked  " + ", ".join(unlock_names)
	var ups: Array = stats.get("upgrades", [])
	mods_label.text = "Upgrades: " + (", ".join(ups) if not ups.is_empty() else "none")
	mode_label.text = str(stats.get("mode_label", "Normal")).to_upper()
	new_best_label.visible = false
	if bool(stats.get("new_best", false)):
		_show_new_best()
	var found: Array = stats.get("discovered", [])
	discoveries_label.visible = not found.is_empty()
	discoveries_label.text = "New fusions discovered: " + ", ".join(found)
	_refresh_history()
	visible = true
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
	new_best_label.pivot_offset = new_best_label.size * 0.5
	var tw := new_best_label.create_tween().set_loops(3)
	tw.tween_property(new_best_label, "scale", Vector2(1.15, 1.15), 0.18).from(Vector2.ONE)
	tw.tween_property(new_best_label, "scale", Vector2.ONE, 0.18)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("restart"):
		EventBus.start_requested.emit(_seed)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm"):
		EventBus.restart_requested.emit()
		get_viewport().set_input_as_handled()


## Extra results lines for the blood level; empty when nothing was spilled.
static func gore_lines(summary: Dictionary) -> String:
	var litres: float = summary.get("blood_litres", 0.0)
	if litres <= 0.0:
		return ""
	return "\nBlood spilled  %.2f L\nGibs  %d" % [litres, int(summary.get("gibs", 0))]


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
	loaded.load(history_path)
	return loaded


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
