class_name EndScreen
extends Control
## Win / lose summary with retry (same seed) and new run.

const REASONS := {
	"time": "The clock ran out.",
	"wall": "You crashed into a wall.",
	"edge": "You slammed into the edge.",
	"self": "You bit your own tail.",
	"enemy": "A beetle got you.",
}

@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var stats_label: Label = %Stats
@onready var mods_label: Label = %Mods
@onready var retry_button: Button = %RetryButton
@onready var new_button: Button = %NewButton
@onready var panel: Control = %Panel

var _seed := 0


func _ready() -> void:
	visible = false
	retry_button.pressed.connect(func() -> void: EventBus.start_requested.emit(_seed))
	new_button.pressed.connect(func() -> void: EventBus.restart_requested.emit())
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.state_changed.connect(func(s: String) -> void:
		if s != "ended":
			visible = false)


func _on_run_ended(won: bool, stats: Dictionary) -> void:
	_seed = stats.get("seed", 0)
	title.text = "OUROBOROS COMPLETE" if won else "GAME OVER"
	title.add_theme_color_override("font_color", Palette.GOLD if won else Palette.DANGER)
	subtitle.text = "You beat all %d rounds." % stats.total_rounds if won else \
		"Round %d of %d. %s" % [stats.round, stats.total_rounds, REASONS.get(stats.reason, "")]
	stats_label.text = "Score  %d\nFruit  %d\nBest combo  x%d\nKills  %d\nSeed  %d" % [
		stats.score, stats.foods, stats.max_combo + 1, stats.kills, stats.seed]
	var mods: Array = stats.get("modifiers", [])
	mods_label.text = "Mutations: " + (", ".join(mods) if not mods.is_empty() else "none")
	visible = true
	modulate.a = 0.0
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.3)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("restart"):
		EventBus.start_requested.emit(_seed)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm"):
		EventBus.restart_requested.emit()
		get_viewport().set_input_as_handled()
