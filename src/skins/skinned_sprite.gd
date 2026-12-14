class_name SkinnedSprite
extends Node2D
## Draws one asset key from the active skin, or placeholder vector art when
## the skin has no PNG for it. Re-skins live on EventBus.skin_changed.
## All art faces right; set flip_h for things that fly left. Hit flashes use
## the shared hit_flash material through an instance shader parameter, plus
## the art's own flash frame when its strip has one.

@export var asset_key: String = ""
## Logical size (1280x720 space) used by placeholder art and as a size hint.
@export var size: Vector2 = Vector2(48, 32)
@export var flip_h: bool = false
@export var tint: Color = Color.WHITE
## Which pose of a multi-pose strip to hold (boss phase, bank amount).
@export var pose: int = 0
## Cosmetic shift. Gameplay position stays put so pickups can bob without
## moving the point the magnet and the soak tests measure.
var draw_offset := Vector2.ZERO

const FLASH_MATERIAL := preload("res://assets/vfx/materials/hit_flash.tres")

## Optional key drawn instead of asset_key while the art set has it (a
## banking ship); placeholders always use asset_key.
var variant: String = "":
	set(value):
		if value != variant:
			variant = value
			refresh()

var _entry: Dictionary = {}
var _time := 0.0
var _flash := 0.0
var _flash_duration := 0.08
var _flash_strength := 1.0


func _ready() -> void:
	material = FLASH_MATERIAL
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: refresh())
	refresh()


func refresh() -> void:
	_entry = {}
	if variant != "":
		_entry = SkinLibrary.lookup(variant)
	if _entry.is_empty() and asset_key != "":
		_entry = SkinLibrary.lookup(asset_key)
	texture_filter = int(_entry.get("texture_filter", CanvasItem.TEXTURE_FILTER_LINEAR)) as CanvasItem.TextureFilter
	queue_redraw()


func has_texture() -> bool:
	return not _entry.is_empty()


func entry() -> Dictionary:
	return _entry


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


## Frame to draw: the pose's looping frames at the art set's fps, or the
## strip's flash frame while flashing. Poses past the art clamp to the last.
static func frame_at(entry: Dictionary, time: float, pose_index: int, flashing: bool) -> int:
	var frames: int = entry.get("frames", 1)
	if frames <= 1:
		return 0
	var flash_frame: int = entry.get("flash_frame", -1)
	if flashing and flash_frame >= 0:
		return flash_frame
	var loop: int = clampi(entry.get("loop", frames), 1, frames)
	var fps: float = entry.get("fps", 12.0)
	var anim := int(time * fps) % loop if loop > 1 else 0
	return mini(maxi(pose_index, 0) * loop + anim, frames - 1)


## Brief white flash for hits. Works for textures and placeholders.
## `strength` scales the white-out (large, constantly hit art wants less).
func flash(duration: float = 0.08, strength: float = 1.0) -> void:
	_flash_duration = maxf(duration, 0.01)
	_flash_strength = clampf(strength, 0.0, 1.0)
	_flash = 1.0
	set_instance_shader_parameter(&"flash", _flash_strength)


func flash_amount() -> float:
	return _flash


func _process(delta: float) -> void:
	_time += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta / _flash_duration)
		set_instance_shader_parameter(&"flash", _flash * _flash_strength)
	queue_redraw()


func _draw() -> void:
	if _entry.is_empty():
		draw_set_transform(draw_offset, 0.0, Vector2.ONE)
		PlaceholderArt.draw(self, asset_key, size, _time, flip_h, tint)
		draw_set_transform(Vector2.ZERO)
		return
	var frame_size: Vector2 = _entry.frame_size
	var frame := frame_at(_entry, _time, pose, _flash > 0.5)
	var draw_size := draw_size_for(_entry, size)
	var flip := Vector2(-1, 1) if flip_h else Vector2.ONE
	draw_set_transform(draw_offset, 0.0, flip)
	draw_texture_rect_region(_entry.texture, Rect2(-draw_size * 0.5, draw_size),
		Rect2(Vector2(frame_size.x * frame, 0), frame_size), tint)
	draw_set_transform(Vector2.ZERO)
