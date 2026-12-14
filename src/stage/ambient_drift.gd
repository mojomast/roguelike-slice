class_name AmbientDrift
extends Node2D

const KEYS := ["ambient_a_strip", "ambient_b_strip", "ambient_c_strip"]
const WEIGHTS := [0.70, 0.25, 0.05]
const FRAME_COUNT := 8
const ANIMATION_FPS := 8.0
const VIEW_SIZE := Vector2(1280.0, 720.0)
const EDGE_MARGIN := 48.0
const DRAW_Z := -90

@export var count: int = 18
@export var min_speed: float = 8.0
@export var max_speed: float = 18.0
@export_range(0.0, 1.0) var alpha: float = 0.6
@export var min_scale: float = 0.75
@export var max_scale: float = 1.5
@export var bob_amplitude: float = 5.0
@export var min_bob_rate: float = 0.6
@export var max_bob_rate: float = 1.4

var sprites: Array[Sprite2D] = []
var _speeds := PackedFloat32Array()
var _base_y := PackedFloat32Array()
var _bob_phases := PackedFloat32Array()
var _bob_rates := PackedFloat32Array()
var _start_frames := PackedInt32Array()
var _elapsed := 0.0


func _init() -> void:
	z_index = DRAW_Z
	z_as_relative = false


func setup(lookup: Callable, rng: RandomNumberGenerator, p_count: int = -1) -> void:
	_clear_pool()
	_elapsed = 0.0
	var desired := maxi(count, 0) if p_count < 0 else maxi(p_count, 0)
	if desired == 0 or rng == null or not lookup.is_valid():
		return
	var available: Array[Dictionary] = []
	var total_weight := 0.0
	for i in KEYS.size():
		var key: String = KEYS[i]
		var entry := resolve(lookup, key)
		var texture := entry.get("texture") as Texture2D
		if texture == null:
			continue
		var weight := float(WEIGHTS[i])
		available.append({"key": key, "entry": entry, "weight": weight})
		total_weight += weight
	if available.is_empty():
		return
	for i in desired:
		var picked := _pick_weighted(available, total_weight, rng)
		var entry: Dictionary = picked.entry
		var sprite := Sprite2D.new()
		sprite.name = "Mote%d" % i
		sprite.texture = entry.texture as Texture2D
		sprite.hframes = FRAME_COUNT
		sprite.frame = rng.randi_range(0, FRAME_COUNT - 1)
		sprite.texture_filter = int(entry.get("texture_filter", CanvasItem.TEXTURE_FILTER_LINEAR)) as CanvasItem.TextureFilter
		sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
		var pixel_scale := float(entry.get("pixel_scale", 1.0))
		sprite.scale = Vector2.ONE * rng.randf_range(min_scale, max_scale) * pixel_scale
		sprite.position = Vector2(
			rng.randf_range(-EDGE_MARGIN, VIEW_SIZE.x + EDGE_MARGIN),
			rng.randf_range(EDGE_MARGIN, VIEW_SIZE.y - EDGE_MARGIN))
		sprite.set_meta(&"ambient_key", String(picked.key))
		sprite.set_meta(&"wrap_count", 0)
		add_child(sprite)
		sprites.append(sprite)
		_start_frames.append(sprite.frame)
		_speeds.append(rng.randf_range(min_speed, max_speed))
		_base_y.append(sprite.position.y)
		_bob_phases.append(rng.randf_range(0.0, TAU))
		_bob_rates.append(rng.randf_range(min_bob_rate, max_bob_rate))
	set_process(not sprites.is_empty())


func pool_size() -> int:
	return sprites.size()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	var dt := maxf(delta, 0.0)
	_elapsed += dt
	var wrap_width := VIEW_SIZE.x + EDGE_MARGIN * 2.0
	for i in sprites.size():
		var sprite := sprites[i]
		var p := sprite.position
		p.x -= _speeds[i] * dt
		p.y = _base_y[i] + sin(_elapsed * _bob_rates[i] + _bob_phases[i]) * bob_amplitude
		var wraps := 0
		while p.x < -EDGE_MARGIN:
			p.x += wrap_width
			wraps += 1
		while p.x > VIEW_SIZE.x + EDGE_MARGIN:
			p.x -= wrap_width
		if wraps > 0:
			sprite.set_meta(&"wrap_count", int(sprite.get_meta(&"wrap_count", 0)) + wraps)
		sprite.position = p
		sprite.frame = posmod(_start_frames[i] + int(_elapsed * ANIMATION_FPS), FRAME_COUNT)


static func resolve(lookup: Callable, key: String) -> Dictionary:
	if not lookup.is_valid():
		return {}
	var source: Dictionary = lookup.call(key)
	var texture := source.get("texture") as Texture2D
	if texture == null or texture.get_height() <= 0:
		return {}
	var frames := int(source.get("frames", 1))
	if frames != 1 and frames != FRAME_COUNT:
		return {}
	if texture.get_width() % FRAME_COUNT != 0:
		return {}
	var entry := source.duplicate()
	entry["frames"] = FRAME_COUNT
	entry["frame_size"] = Vector2(texture.get_width() / float(FRAME_COUNT), texture.get_height())
	entry["loop"] = FRAME_COUNT
	entry["fps"] = ANIMATION_FPS
	return entry


static func _pick_weighted(available: Array[Dictionary], total_weight: float,
		rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randf() * total_weight
	for item in available:
		roll -= float(item.weight)
		if roll < 0.0:
			return item
	return available.back()


func _clear_pool() -> void:
	for sprite in sprites:
		if is_instance_valid(sprite):
			remove_child(sprite)
			sprite.free()
	sprites.clear()
	_speeds = PackedFloat32Array()
	_base_y = PackedFloat32Array()
	_bob_phases = PackedFloat32Array()
	_bob_rates = PackedFloat32Array()
	_start_frames = PackedInt32Array()
	set_process(false)
