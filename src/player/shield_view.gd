class_name ShieldView
extends Node2D
## Force-field bubble around the ship (shield.gdshader). Each absorbed hit
## starts a ripple from the impact point; up to four ripple independently.

@export var radius := 34.0

var _mat: ShaderMaterial
var _hits: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var _next := 0


func _ready() -> void:
	_mat = (preload("res://assets/vfx/materials/shield.tres") as ShaderMaterial).duplicate()
	material = _mat
	visible = false


func ripple(world_pos: Vector2) -> void:
	var local := (world_pos - global_position) / (radius * 2.0) + Vector2(0.5, 0.5)
	_hits[_next] = Vector4(local.x, local.y, 0.0, 1.0)
	_next = (_next + 1) % _hits.size()


func _process(delta: float) -> void:
	if not visible:
		return
	for i in _hits.size():
		if _hits[i].w > 0.0:
			_hits[i].z += delta
			if _hits[i].z > 1.0:
				_hits[i] = Vector4.ZERO
	_mat.set_shader_parameter("hits", _hits)
	modulate = Color(1, 1, 1, 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.01))


func _draw() -> void:
	draw_texture_rect(VfxTextures.get_texture("white"), Rect2(-radius, -radius, radius * 2.0, radius * 2.0), false)
