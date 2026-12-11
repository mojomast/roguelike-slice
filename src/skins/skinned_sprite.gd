class_name SkinnedSprite
extends Node2D
## Draws one asset key from the active skin, or placeholder vector art when
## the skin has no PNG for it. Re-skins live on EventBus.skin_changed.
## All art faces right; set flip_h for things that fly left. Hit flashes use
## the shared hit_flash material through an instance shader parameter.

@export var asset_key: String = ""
## Logical size (1280x720 space) used by placeholder art and as a size hint.
@export var size: Vector2 = Vector2(48, 32)
@export var flip_h: bool = false
@export var tint: Color = Color.WHITE

const FLASH_MATERIAL := preload("res://assets/vfx/materials/hit_flash.tres")

var _entry: Dictionary = {}
var _time := 0.0
var _flash := 0.0
var _flash_duration := 0.08


func _ready() -> void:
	material = FLASH_MATERIAL
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: refresh())
	refresh()


func refresh() -> void:
	_entry = SkinLibrary.lookup(asset_key) if asset_key != "" else {}
	queue_redraw()


func has_texture() -> bool:
	return not _entry.is_empty()


## On-screen size of one frame: fitted inside the logical size for art sets
## that ask for it (styles render at different resolutions), else pixel_scale.
static func draw_size_for(entry: Dictionary, logical: Vector2) -> Vector2:
	var frame_size: Vector2 = entry.frame_size
	var fit: bool = entry.get("fit", false)
	if fit and frame_size.x > 0.0 and frame_size.y > 0.0:
		var fit_scale: float = entry.get("fit_scale", 1.0)
		return frame_size * minf(logical.x / frame_size.x, logical.y / frame_size.y) * fit_scale
	var pixel_scale: float = entry.get("pixel_scale", 0.5)
	return frame_size * pixel_scale


## Brief white flash for hits. Works for textures and placeholders.
func flash(duration: float = 0.08) -> void:
	_flash_duration = maxf(duration, 0.01)
	_flash = 1.0
	set_instance_shader_parameter(&"flash", 1.0)


func flash_amount() -> float:
	return _flash


func _process(delta: float) -> void:
	_time += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta / _flash_duration)
		set_instance_shader_parameter(&"flash", _flash)
	queue_redraw()


func _draw() -> void:
	if _entry.is_empty():
		PlaceholderArt.draw(self, asset_key, size, _time, flip_h, tint)
		return
	var frames: int = _entry.frames
	var frame_size: Vector2 = _entry.frame_size
	var fps: float = _entry.get("fps", 12.0)
	var frame := int(_time * fps) % frames if frames > 1 else 0
	var draw_size := draw_size_for(_entry, size)
	if flip_h:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(_entry.texture, Rect2(-draw_size * 0.5, draw_size),
		Rect2(Vector2(frame_size.x * frame, 0), frame_size), tint)
	draw_set_transform(Vector2.ZERO)
