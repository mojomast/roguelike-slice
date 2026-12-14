class_name WeaveIntensity
extends CanvasLayer
## A pause-time control like the CRT / stats toggles. Keep this preference
## separate: the core settings writer replaces its entire ConfigFile.

const PATH := "user://weapon_fx.cfg"
const NAMES := ["Off", "Low", "Full"]
var level := 2
var _button := Button.new()
var _left := 0.0


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		level = clampi(int(cfg.get_value("weave", "intensity", 2)), 0, 2)
	add_child(_button)
	_button.focus_mode = Control.FOCUS_NONE
	_button.position = Vector2(16, 662)
	_button.custom_minimum_size = Vector2(208, 38)
	_button.pressed.connect(cycle)
	EventBus.pause_toggled.connect(_pause)
	_pause(false)


func _pause(paused: bool) -> void:
	_button.text = "Weapon FX: %s   [F8]" % NAMES[level]
	_button.visible = paused
	_left = 0.0
	set_process(false)


func cycle() -> void:
	level = (level + 2) % 3
	var cfg := ConfigFile.new()
	cfg.set_value("weave", "intensity", level)
	cfg.save(PATH)
	_pause(true)
	_left = 1.4
	set_process(true)


func _process(dt: float) -> void:
	_left -= dt
	if _left <= 0.0 and not get_tree().paused:
		_pause(false)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		cycle()
		get_viewport().set_input_as_handled()
