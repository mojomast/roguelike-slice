class_name AfterimageBlock
extends VfxBlock
## Spawns fading copies of a target sprite at a fixed interval while the
## effect is active: a speed afterimage for the ship, or a ghost for a beam.
## Ghost sprites are preallocated (pooled) at build time; each one fades over
## its lifetime and is reused. The sprite source is taken from opts["sprite"],
## opts["target"], the attached VfxInstance target, or a drawable child of it.

const KNOWN_PARAMS: Array[String] = ["interval", "lifetime", "max_ghosts", "color", "blend"]

var _ghosts: Array[Sprite2D] = []
var _ages := PackedFloat32Array()
var _alive := PackedByteArray()
var _base := PackedColorArray()
var _interval := 0.04
var _lifetime := 0.3
var _since := 0.0
var _cursor := 0
var _stopped := false
var _spawned := 0
var _color := Color.WHITE
var _source: Node


func _build() -> void:
	_interval = maxf(float(p("interval", 0.04)), 0.001)
	_lifetime = maxf(float(p("lifetime", 0.3)), 0.01)
	var count := maxi(int(p("max_ghosts", int(ceil(_lifetime / _interval)) + 2)), 2)
	_ghosts.resize(count)
	_ages.resize(count)
	_alive.resize(count)
	_base.resize(count)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if String(p("blend", "add")) == "add" \
		else CanvasItemMaterial.BLEND_MODE_MIX
	for i in count:
		var ghost := Sprite2D.new()
		ghost.centered = true
		ghost.region_enabled = true
		ghost.material = mat
		ghost.visible = false
		add_child(ghost)
		_ghosts[i] = ghost


func _start() -> void:
	_stopped = false
	_since = 0.0
	_cursor = 0
	_spawned = 0
	_alive.fill(0)
	for ghost in _ghosts:
		ghost.visible = false
	_color = tint()
	_source = _resolve_source()
	_spawn()


func _tick(dt: float) -> void:
	if not _stopped:
		_since += dt
		while _since >= _interval:
			_since -= _interval
			_spawn()
	for i in _ghosts.size():
		if _alive[i] == 0:
			continue
		_ages[i] += dt
		var t := _ages[i] / _lifetime
		if t >= 1.0:
			_alive[i] = 0
			_ghosts[i].visible = false
		else:
			var base := _base[i]
			_ghosts[i].modulate = Color(base.r, base.g, base.b,
				base.a * (1.0 - t) * intensity())


func _stop() -> void:
	_stopped = true


func _reset() -> void:
	_stopped = false
	_since = 0.0
	_cursor = 0
	_spawned = 0
	_alive.fill(0)
	for ghost in _ghosts:
		ghost.visible = false


func _finished() -> bool:
	return _stopped and ghost_count() == 0


func _resolve_source() -> Node:
	var from_opts: Variant = opts.get("sprite", null)
	if from_opts is Node:
		return from_opts
	from_opts = opts.get("target", null)
	if from_opts is Node:
		return from_opts
	var inst := get_parent()
	if inst:
		var attached: Variant = inst.get("_target")
		if attached is Node:
			return attached
	return null


func _find_drawable(node: Node) -> Node:
	if node is SkinnedSprite or node is Sprite2D:
		return node
	for child in node.get_children():
		var found := _find_drawable(child)
		if found != null:
			return found
	return null


func _capture() -> Dictionary:
	if _source == null or not is_instance_valid(_source):
		return {}
	var drawable := _find_drawable(_source)
	if drawable == null:
		return {}
	if drawable is SkinnedSprite:
		return _capture_skinned(drawable as SkinnedSprite)
	return _capture_sprite(drawable as Sprite2D)


func _capture_skinned(sprite: SkinnedSprite) -> Dictionary:
	var entry := sprite.entry()
	if entry.is_empty():
		return {}
	var texture: Texture2D = entry.get("texture")
	if texture == null:
		return {}
	var frame_size: Vector2 = entry.get("frame_size", Vector2.ONE)
	var frame := SkinnedSprite.frame_at(entry, 0.0, sprite.pose, false)
	var draw_size := SkinnedSprite.draw_size_for(entry, sprite.size)
	var scale := Vector2(draw_size.x / maxf(frame_size.x, 1.0),
		draw_size.y / maxf(frame_size.y, 1.0))
	return {
		"texture": texture,
		"region": Rect2(Vector2(frame_size.x * frame, 0.0), frame_size),
		"scale": scale,
		"offset": sprite.global_position - _origin(),
		"rotation": sprite.global_rotation,
		"flip": sprite.flip_h,
		"color": sprite.tint,
	}


func _capture_sprite(sprite: Sprite2D) -> Dictionary:
	if sprite.texture == null:
		return {}
	var region := sprite.region_rect
	if not sprite.region_enabled:
		region = Rect2(Vector2.ZERO, sprite.texture.get_size())
	var offset := sprite.offset.rotated(sprite.global_rotation) * sprite.scale
	return {
		"texture": sprite.texture,
		"region": region,
		"scale": sprite.scale,
		"offset": sprite.global_position - _origin() + offset,
		"rotation": sprite.global_rotation,
		"flip": sprite.flip_h,
		"color": sprite.modulate,
	}


func _origin() -> Vector2:
	var parent := get_parent()
	if parent is Node2D:
		return (parent as Node2D).global_position
	return global_position


func _spawn() -> void:
	var data := _capture()
	if data.is_empty():
		return
	var slot := _cursor
	var ghost := _ghosts[slot]
	var base: Color = (data.get("color", Color.WHITE) as Color) * _color
	_base[slot] = base
	_ages[slot] = 0.0
	_alive[slot] = 1
	ghost.texture = data.get("texture")
	ghost.region_rect = data.get("region")
	ghost.scale = data.get("scale")
	ghost.position = data.get("offset")
	ghost.rotation = float(data.get("rotation", 0.0))
	ghost.flip_h = bool(data.get("flip", false))
	ghost.modulate = Color(base.r, base.g, base.b, base.a * intensity())
	ghost.visible = true
	_cursor = (_cursor + 1) % _ghosts.size()
	_spawned += 1


func ghost_count() -> int:
	var n := 0
	for a in _alive:
		if a != 0:
			n += 1
	return n


func peak_alpha() -> float:
	var peak := 0.0
	for i in _alive.size():
		if _alive[i] != 0:
			peak = maxf(peak, _ghosts[i].modulate.a)
	return peak


func total_spawned() -> int:
	return _spawned


func ghost_lifetime() -> float:
	return _lifetime


func interval() -> float:
	return _interval
