class_name LightPopBlock
extends VfxBlock
## Short-lived PointLight2D that lights normal-mapped sprites around an
## explosion or muzzle. A global cap (profile.max_lights) keeps the number
## of live lights inside the budget; extra pops are skipped.

const KNOWN_PARAMS: Array[String] = ["energy", "radius", "color", "duration", "height"]

static var live_lights := 0

var _light: PointLight2D
var _counted := false
var _duration := 0.15


func _build() -> void:
	_duration = float(p("duration", 0.15))
	_light = PointLight2D.new()
	_light.texture = VfxTextures.get_texture("soft")
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	_light.height = float(p("height", 40.0))
	_light.enabled = false
	add_child(_light)


func _start() -> void:
	if live_lights >= profile.max_lights:
		running = false
		return
	live_lights += 1
	_counted = true
	_light.color = VfxBlock.color_param(p("color", Color(1, 0.7, 0.4)), Color.WHITE) * tint()
	_light.texture_scale = float(p("radius", 160.0)) * 2.0 / 64.0 * intensity()
	_light.enabled = true
	_tick(0.0)


func _tick(_dt: float) -> void:
	var t := clampf(elapsed / _duration, 0.0, 1.0)
	_light.energy = float(p("energy", 2.0)) * (1.0 - t) * (1.0 - t)
	if t >= 1.0:
		_release()


func _reset() -> void:
	_release()


func _release() -> void:
	_light.enabled = false
	if _counted:
		_counted = false
		live_lights -= 1


func _finished() -> bool:
	return elapsed >= _duration
