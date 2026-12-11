class_name TitleScreen
extends Control
## Title: animated ouroboros, optional seed entry, start.

@onready var seed_edit: LineEdit = %SeedEdit
@onready var start_button: Button = %StartButton
@onready var prompt: Label = %Prompt
@onready var title: Label = %Title

var _time := 0.0


func _ready() -> void:
	start_button.pressed.connect(_start)
	seed_edit.text_submitted.connect(func(_t: String) -> void: _start())
	EventBus.state_changed.connect(func(s: String) -> void:
		visible = s == "title"
		if visible:
			start_button.grab_focus.call_deferred())
	title.resized.connect(func() -> void: title.pivot_offset = title.size * 0.5)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	prompt.modulate.a = 0.45 + 0.55 * absf(sin(_time * 2.5))
	title.rotation = sin(_time * 1.3) * 0.02
	queue_redraw()


func _start() -> void:
	var text := seed_edit.text.strip_edges()
	EventBus.start_requested.emit(int(text) if text.is_valid_int() else -1)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("confirm") and not seed_edit.has_focus():
		_start()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var center := size * Vector2(0.5, 0.42)
	var radius := 230.0
	var segments := 34
	for i in segments:
		var k := float(i) / segments
		var ang := -_time * 0.9 + k * TAU * 0.86
		var p := center + Vector2.from_angle(ang) * Vector2(radius * 1.5, radius * 0.75)
		var col := Palette.SNAKE_HEAD.lerp(Palette.SNAKE_TAIL, k)
		draw_circle(p, lerpf(22.0, 8.0, k), Color(col, 0.22))
	var head_ang := -_time * 0.9
	var hp := center + Vector2.from_angle(head_ang) * Vector2(radius * 1.5, radius * 0.75)
	draw_circle(hp, 26.0, Color(Palette.SNAKE_HEAD, 0.35))
