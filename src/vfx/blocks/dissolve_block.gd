class_name DissolveBlock
extends VfxBlock
## Noise-threshold dissolve drawn on a shared dissolve material. `progress`
## runs 0 (solid) -> 1 (gone) over `duration`; it emits `completed` once so a
## caller (or the pool, through is_finished) can reclaim the instance.

signal completed

const DEFAULT_MATERIAL := preload("res://assets/vfx/materials/dissolve.tres")
const KNOWN_PARAMS: Array[String] = ["duration", "color", "size"]

var progress := 0.0

var _duration := 0.5
var _size := 64.0
var _color := Color.WHITE
var _reported := false


func _build() -> void:
	_duration = maxf(float(p("duration", 0.5)), 0.01)
	_size = maxf(float(p("size", 64.0)), 1.0)
	_color = VfxBlock.color_param(p("color", Color.WHITE), Color.WHITE)
	material = def.material if def.material else DEFAULT_MATERIAL


func _start() -> void:
	_reported = false
	progress = 0.0
	_apply()


func _tick(_dt: float) -> void:
	progress = clampf(elapsed / _duration, 0.0, 1.0)
	_apply()
	if progress >= 1.0 and not _reported:
		_reported = true
		completed.emit()


func _reset() -> void:
	progress = 0.0
	_reported = false
	_apply()


func _finished() -> bool:
	return progress >= 1.0


func _apply() -> void:
	set_instance_shader_parameter(&"dissolve", progress)
	modulate = _color * tint()
	queue_redraw()


func _draw() -> void:
	if not running:
		return
	var rect := Rect2(-_size * 0.5, -_size * 0.5, _size, _size)
	draw_texture_rect(VfxTextures.get_texture("white"), rect, false)
