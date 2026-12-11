class_name SkinnedSprite
extends Node2D
## Draws one asset key from the active skin, or placeholder vector art when
## the skin has no PNG for it. Re-skins live on EventBus.skin_changed.
## All art faces right; set flip_h for things that fly left.

@export var asset_key: String = ""
## Logical size (1280x720 space) used by placeholder art and as a size hint.
@export var size: Vector2 = Vector2(48, 32)
@export var flip_h: bool = false
@export var tint: Color = Color.WHITE

var _entry: Dictionary = {}
var _time := 0.0
var _flash_tween: Tween


func _ready() -> void:
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: refresh())
	refresh()


func refresh() -> void:
	_entry = SkinLibrary.lookup(asset_key) if asset_key != "" else {}
	queue_redraw()


func has_texture() -> bool:
	return not _entry.is_empty()


## Brief over-bright flash for hits. Works for textures and placeholders.
func flash(duration: float = 0.08) -> void:
	if _flash_tween:
		_flash_tween.kill()
	modulate = Color(4, 4, 4, 1)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, duration)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _entry.is_empty():
		PlaceholderArt.draw(self, asset_key, size, _time, flip_h, tint)
		return
	var skin := SkinLibrary.current()
	var frames: int = _entry.frames
	var frame_size: Vector2 = _entry.frame_size
	var frame := int(_time * skin.anim_fps) % frames if frames > 1 else 0
	var draw_size := frame_size * skin.pixel_scale
	if flip_h:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(_entry.texture, Rect2(-draw_size * 0.5, draw_size),
		Rect2(Vector2(frame_size.x * frame, 0), frame_size), tint)
	draw_set_transform(Vector2.ZERO)
