class_name GoreDecals
extends Node2D
## GORE-2: persistent blood splatter decals for the blood level.
##
## World decals are dropped where blood lands (projected onto the ground) and
## scroll left with the level track; a few extra splats sit on the screen edges.
## Everything fades out over 6-10 s. The pool is capped at
## `MAX_DECALS * GoreSystem.scale()` and the oldest decal is dropped first.
##
## Uses `gore_decal.gdshader` (noise splat mask + wet highlight) through one
## MultiMesh draw. Purely visual: owns a cosmetic RNG only.

const BLOOD_ROLE := &"blood"
const BLOOD_BASE := Color(0.58, 0.045, 0.055, 1.0)

const MAX_DECALS := 64
const MIN_LIFE := 8.0
const MAX_LIFE := 14.0
## Seconds before expiry over which a decal fades to nothing.
const FADE_TIME := 2.5
## Seconds a fresh splat keeps its wet sheen.
const DRY_TIME := 2.0

const SIZE_MIN := 48.0
const SIZE_MAX := 92.0
## Ground splats are flattened along y.
const FLATNESS := 0.62
const ROTATION := Vector2(-0.18, 0.18)

## Fallback track scroll in px/s (the level 3 stages use 95).
const SCROLL_SPEED := 95.0
const GROUND_MARGIN := 44.0
const EDGE_MARGIN := 22.0
## Chance that an event also leaves a splat on a screen edge.
const EDGE_CHANCE := 0.35

const RNG_SEED := 0xDECA15
const STRIDE := 16

var scroll_speed := SCROLL_SPEED

var _rng := RandomNumberGenerator.new()

var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _rot := PackedFloat32Array()
var _edge := PackedByteArray()
var _pool := PackedByteArray()

var _mmi: MultiMeshInstance2D
var _mm: MultiMesh
var _buffer := PackedFloat32Array()
var _mat: ShaderMaterial


func _ready() -> void:
	z_index = 23
	_rng.seed = RNG_SEED
	_ensure_render()
	EventBus.enemy_damaged.connect(_on_enemy_damaged)
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.shield_hit.connect(_on_shield_hit)
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_changed.connect(_on_level_changed)


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


## Live decal count after the current intensity cap.
func decal_cap() -> int:
	return int(floor(float(MAX_DECALS) * GoreSystem.scale()))


func live_count() -> int:
	return _x.size()


func decal_position(index: int) -> Vector2:
	if index < 0 or index >= _x.size():
		return Vector2.ZERO
	return Vector2(_x[index], _y[index])


func decal_alpha(index: int) -> float:
	if index < 0 or index >= _age.size():
		return 0.0
	return clampf((_life[index] - _age[index]) / FADE_TIME, 0.0, 1.0)


## Drops a ground splat at `at` (world/screen position). Returns the pool size.
## `size` <= 0 picks from the usual range.
func spawn_decal(at: Vector2, size: float = -1.0) -> int:
	return _append(at, false, size, false)


## A wide blood pool. Counts against the same decal cap.
func spawn_pool(at: Vector2) -> int:
	return _append(at, false, _rng.randf_range(110.0, 168.0), true)


## Drops a splat pinned to the screen edge (it does not scroll).
func spawn_edge_decal(at: Vector2) -> int:
	return _append(at, true)


## Places `count` splats around the screen border.
func spawn_edge_decals(count: int) -> int:
	if not GoreSystem.active():
		return 0
	var size := _view_size()
	for i in maxi(0, count):
		var on_left := _rng.randf() < 0.5
		var x := _rng.randf_range(0.0, EDGE_MARGIN) if on_left \
			else size.x - _rng.randf_range(0.0, EDGE_MARGIN)
		var y := _rng.randf_range(size.y * 0.12, size.y * 0.88)
		spawn_edge_decal(Vector2(x, y))
	return _x.size()


func clear() -> void:
	_x.clear()
	_y.clear()
	_age.clear()
	_life.clear()
	_size.clear()
	_seed.clear()
	_rot.clear()
	_edge.clear()
	_pool.clear()
	if _mm != null:
		_mm.visible_instance_count = 0


func advance(dt: float) -> void:
	if not GoreSystem.active():
		if not _x.is_empty():
			clear()
		return
	var cap := decal_cap()
	while _x.size() > cap:
		_remove_oldest()
	if dt <= 0.0:
		_write_buffer()
		return
	var dx := scroll_speed * dt
	var w := 0
	var count := _x.size()
	for r in count:
		var age := _age[r] + dt
		if age >= _life[r]:
			continue
		var x := _x[r]
		var y := _y[r]
		if _edge[r] == 0:
			x -= dx
		if w != r:
			_x[w] = x
			_y[w] = y
			_age[w] = age
			_life[w] = _life[r]
			_size[w] = _size[r]
			_seed[w] = _seed[r]
			_rot[w] = _rot[r]
			_edge[w] = _edge[r]
			_pool[w] = _pool[r]
		else:
			_x[r] = x
			_y[r] = y
			_age[r] = age
		w += 1
	if w != _x.size():
		_resize(w)
	_write_buffer()


func _append(at: Vector2, edge: bool, size: float = -1.0, pool: bool = false) -> int:
	if not GoreSystem.active():
		return 0
	var cap := decal_cap()
	if cap <= 0:
		return 0
	_ensure_render()
	while _x.size() >= cap:
		_remove_oldest()
	var splat := size if size > 0.0 else _rng.randf_range(SIZE_MIN, SIZE_MAX)
	_x.append(at.x)
	_y.append(at.y)
	_age.append(0.0)
	_life.append(_rng.randf_range(MIN_LIFE, MAX_LIFE))
	_size.append(splat)
	_seed.append(_rng.randf())
	_rot.append(_rng.randf_range(ROTATION.x, ROTATION.y))
	_edge.append(1 if edge else 0)
	_pool.append(1 if pool else 0)
	_write_buffer()
	return _x.size()


func _remove_oldest() -> void:
	if _x.is_empty():
		return
	_x.remove_at(0)
	_y.remove_at(0)
	_age.remove_at(0)
	_life.remove_at(0)
	_size.remove_at(0)
	_seed.remove_at(0)
	_rot.remove_at(0)
	_edge.remove_at(0)
	_pool.remove_at(0)


func _resize(count: int) -> void:
	_x.resize(count)
	_y.resize(count)
	_age.resize(count)
	_life.resize(count)
	_size.resize(count)
	_seed.resize(count)
	_rot.resize(count)
	_edge.resize(count)
	_pool.resize(count)


func _view_size() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_visible_rect().size
	return Vector2(1280.0, 720.0)


func _ground_y() -> float:
	return _view_size().y - GROUND_MARGIN + _rng.randf_range(-8.0, 8.0)


func _blood_color() -> Color:
	return VfxTintProfile.resolve_color_for(GoreSystem.active_tint(), BLOOD_ROLE, BLOOD_BASE)


func _on_enemy_damaged(_enemy_id: StringName, position: Vector2) -> void:
	if not GoreSystem.active():
		return
	spawn_decal(Vector2(position.x, _ground_y()))


func _on_enemy_destroyed(_enemy_id: StringName, position: Vector2, _points: int) -> void:
	if not GoreSystem.active():
		return
	# The burst stays where the body was, then a flatter stain scrolls with the floor.
	spawn_decal(position, _rng.randf_range(72.0, 120.0))
	var jitter := Vector2(_rng.randf_range(-36.0, 36.0), _rng.randf_range(-22.0, 22.0))
	spawn_decal(position + jitter, _rng.randf_range(48.0, 84.0))
	if _rng.randf() < 0.7:
		spawn_pool(position + Vector2(0.0, 10.0))
	spawn_decal(Vector2(position.x, _ground_y()))
	if _rng.randf() < EDGE_CHANCE:
		spawn_edge_decals(1)


func _on_shield_hit(position: Vector2) -> void:
	if not GoreSystem.active():
		return
	spawn_decal(Vector2(position.x, _ground_y()))


func _on_player_died(position: Vector2, _lives_left: int) -> void:
	if not GoreSystem.active():
		return
	spawn_decal(Vector2(position.x, _ground_y()))
	spawn_edge_decals(2)


func _on_level_changed(_level_id: StringName, _display_name: String) -> void:
	clear()


func _ensure_render() -> void:
	if _mmi != null:
		return
	_mmi = MultiMeshInstance2D.new()
	_mmi.name = "DecalBatch"
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm.mesh = quad
	_mm.instance_count = MAX_DECALS
	_mm.visible_instance_count = 0
	_mmi.multimesh = _mm
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://src/vfx/gore/shaders/gore_decal.gdshader")
	var atlas := _build_atlas([
		"res://assets/level3/gore/splat_1.png",
		"res://assets/level3/gore/splat_2.png",
		"res://assets/level3/gore/splat_3.png",
		"res://assets/level3/gore/splat_4.png",
	], 128)
	if atlas != null:
		_mmi.texture = atlas
		_mat.set_shader_parameter(&"use_atlas", 1.0)
	var pool_res: Resource = load("res://assets/level3/gore/blood_pool.png")
	var pool_tex := pool_res as Texture2D
	if pool_tex != null:
		_mat.set_shader_parameter(&"pool_tex", pool_tex)
	_mmi.material = _mat
	add_child(_mmi)
	_buffer.resize(MAX_DECALS * STRIDE)


func _write_buffer() -> void:
	if _mm == null:
		return
	var blood := _blood_color()
	var index := 0
	for i in _x.size():
		var alpha := clampf((_life[i] - _age[i]) / FADE_TIME, 0.0, 1.0)
		var wet := clampf(1.0 - _age[i] / DRY_TIME, 0.0, 1.0)
		var s := _size[i]
		var tint := Color(blood.r, blood.g, blood.b, blood.a * alpha)
		var wide := 1.7 if _pool[i] == 1 else 1.0
		var flat := 0.46 if _pool[i] == 1 else FLATNESS
		if _pool[i] == 1:
			tint = Color(1.0, 0.82, 0.8, alpha)
		elif _mmi.texture != null:
			tint = Color(1.0, 0.9, 0.88, alpha)
		var xform := Transform2D(_rot[i], Vector2(s * wide, s * flat), 0.0, Vector2(_x[i], _y[i]))
		_write_instance(index, xform, tint, _seed[i], wet, 1.0 if _pool[i] == 1 else 0.0)
		index += 1
	_mm.visible_instance_count = index
	_mm.buffer = _buffer


func _write_instance(index: int, xform: Transform2D, color: Color, noise_seed: float, wet: float, pool: float = 0.0) -> void:
	var o := index * STRIDE
	_buffer[o] = xform.x.x
	_buffer[o + 1] = xform.y.x
	_buffer[o + 2] = 0.0
	_buffer[o + 3] = xform.origin.x
	_buffer[o + 4] = xform.x.y
	_buffer[o + 5] = xform.y.y
	_buffer[o + 6] = 0.0
	_buffer[o + 7] = xform.origin.y
	_buffer[o + 8] = color.r
	_buffer[o + 9] = color.g
	_buffer[o + 10] = color.b
	_buffer[o + 11] = color.a
	_buffer[o + 12] = noise_seed
	_buffer[o + 13] = wet
	_buffer[o + 14] = pool
	_buffer[o + 15] = 0.0


static func _build_atlas(paths: Array[String], cell: int) -> Texture2D:
	var image := Image.create(cell * paths.size(), cell, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var painted := 0
	for i in paths.size():
		var res: Resource = load(paths[i])
		var tex := res as Texture2D
		if tex == null:
			continue
		var src := tex.get_image()
		if src == null or src.is_empty():
			continue
		if src.get_format() != Image.FORMAT_RGBA8:
			src.convert(Image.FORMAT_RGBA8)
		src.resize(cell, cell, Image.INTERPOLATE_NEAREST)
		image.blit_rect(src, Rect2i(0, 0, cell, cell), Vector2i(i * cell, 0))
		painted += 1
	if painted == 0:
		return null
	return ImageTexture.create_from_image(image)
