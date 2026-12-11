class_name TitleScreen
extends Control
## Title: a ship sweeping past a capsule-bar backdrop, optional seed entry, start.
## The ship is the protagonist's menu-resolution art when the art set has it.

const HERO_KEY := "player_ship_hero"
const HERO_SIZE := Vector2(160, 80)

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
	var labels := ["SPEED", "MISSILE", "DOUBLE", "LASER", "OPTION", "?"]
	var box := Vector2(150, 40)
	var start := Vector2(size.x * 0.5 - box.x * 3.0 - 15.0, size.y - 90.0)
	var lit := int(_time * 2.0) % labels.size()
	var font := ThemeDB.fallback_font
	for i in labels.size():
		var r := Rect2(start + Vector2(i * (box.x + 6.0), 0), box)
		var on := i == lit
		draw_rect(r, Color(Palette.CAPSULE, 0.85) if on else Color(0.08, 0.1, 0.2, 0.9))
		draw_rect(r, Palette.glow(Palette.PLAYER, 1.2), false, 2.0)
		draw_string(font, r.position + Vector2(0, 27), labels[i], HORIZONTAL_ALIGNMENT_CENTER, box.x, 18,
			Palette.TEXT if on else Palette.TEXT_DIM)
	var ship_x := fmod(_time * 260.0, size.x + 400.0) - 200.0
	var y := size.y * 0.78 + sin(_time * 2.0) * 14.0
	var hero := SkinLibrary.lookup(HERO_KEY)
	if hero.is_empty():
		PlaceholderArt.draw(self, "player_ship", Vector2(96, 48), _time, false, Color.WHITE, Vector2(ship_x, y))
	else:
		var d := SkinnedSprite.draw_size_for(hero, HERO_SIZE)
		draw_texture_rect(hero.texture, Rect2(Vector2(ship_x, y) - d * 0.5, d), false)
