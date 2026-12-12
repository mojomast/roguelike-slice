class_name VfxBlock
extends Node2D
## Base for every VFX building block. A block is built once per pooled
## VfxInstance (setup), then started, ticked and reset many times without
## allocating. Every subclass declares `const KNOWN_PARAMS` (param names it
## reads) so VfxBlocks.validate can reject typos in .tres files.

var def: VfxBlockDef
var profile: VfxProfile
var running := false
var elapsed := 0.0
var opts: Dictionary = {}


func setup(p_def: VfxBlockDef, p_profile: VfxProfile) -> void:
	def = p_def
	profile = p_profile
	visible = false
	_build()


func start(p_opts: Dictionary) -> void:
	opts = p_opts
	if def.skip_if_art != "" and not SkinLibrary.lookup(def.skip_if_art).is_empty():
		running = false
		visible = false
		return
	running = true
	elapsed = 0.0
	visible = true
	_start()


func tick(dt: float) -> void:
	if running:
		elapsed += dt
		_tick(dt)


## Attached effects: stop emitting/recording but let the visuals finish.
func stop() -> void:
	_stop()


func reset() -> void:
	running = false
	visible = false
	_reset()


func is_finished() -> bool:
	return not running or _finished()


func set_param(_key: StringName, _value: Variant) -> void:
	pass


func p(key: String, default: Variant) -> Variant:
	return def.params.get(key, default)


## Opacity/size multiplier passed by the caller (0..1+).
func intensity() -> float:
	return float(opts.get("intensity", 1.0))


func tint() -> Color:
	return opts.get("color", Color.WHITE)


static func color_param(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	if value is String and Color.html_is_valid(value):
		return Color.html(value)
	return fallback


# --- Overridable hooks ----------------------------------------------------
func _build() -> void:
	pass


func _start() -> void:
	pass


func _tick(_dt: float) -> void:
	pass


func _stop() -> void:
	pass


func _reset() -> void:
	pass


func _finished() -> bool:
	return true
