class_name RearViewPresenter
extends Node2D

const ART_ROOT: String = "res://assets/rearview/"
const FAR_TEXTURE: String = ART_ROOT + "neon_reef/tunnel_far.png"
const RING_TEXTURES: Array[String] = [
	ART_ROOT + "neon_reef/tunnel_ring_a.png",
	ART_ROOT + "neon_reef/tunnel_ring_b.png",
]
const SHIP_POSES: Array[StringName] = [
	&"ship_rear", &"ship_bank_left", &"ship_bank_right", &"ship_pitch_up", &"ship_pitch_down",
]
const ENTITY_TEXTURES: Dictionary = {
	&"drone": ART_ROOT + "neon_reef/obstacle_pylon.png",
	&"obstacle": ART_ROOT + "neon_reef/obstacle_gate.png",
	&"pickup": ART_ROOT + "neon_reef/tunnel_ring_a.png",
}
const TUNNEL_SEGMENT: String = ART_ROOT + "neon_reef/tunnel_segment.glb"
const SUPPORTED_3D_RENDERERS: Array[String] = ["forward_plus", "mobile", "gl_compatibility"]
const RING_COUNT: int = 6
const RING_SPACING: float = 4.0
const RING_RADIUS: float = 3.48
const MIN_RING_DEPTH: float = 0.2
const ENTITY_VISUAL_SCALE: float = 1.8
const SHIP_RADIUS: float = 0.52
const RETICLE_RADIUS: float = 12.0
const RETICLE_ARM: float = 20.0
const RETICLE_COLOR := Color(0.45, 0.95, 1.0, 0.9)
const CAMERA_FOLLOW: float = 0.12

var projector: DepthProjector = null
var _enabled: bool = false
var _hybrid: bool = false
var _textures: Dictionary = {}
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _segments: Array[Node3D] = []
var _distance: float = 0.0
var _player := Vector3(0.0, 0.0, 4.0)
var _reticle := Vector2(640.0, 360.0)
var _bank_pose: StringName = &"ship_rear"
var _blend: float = 0.0
var _space: RailSpace = null
var _entity_kinds: Dictionary = {}
var _reduced_motion: bool = false


func bind(p_projector: DepthProjector) -> void:
	projector = p_projector
	_enabled = DisplayServer.get_name() != "headless" and projector != null
	if not _enabled:
		_hybrid = false
		return
	_load_textures()
	_setup_hybrid()
	queue_redraw()


func update_view(distance: float, player: Vector3, reticle: Vector2, bank_pose: StringName,
		blend: float, space: RailSpace, entity_kinds: Dictionary, reduced_motion: bool) -> void:
	if not _enabled:
		return
	_distance = distance
	_player = player
	_reticle = reticle
	_bank_pose = bank_pose
	_blend = clampf(blend, 0.0, 1.0)
	_space = space
	_entity_kinds = entity_kinds
	_reduced_motion = reduced_motion
	_update_environment()
	queue_redraw()


func is_render_enabled() -> bool:
	return _enabled


func is_hybrid() -> bool:
	return _hybrid


func _draw() -> void:
	if not _enabled or projector == null:
		return
	_draw_fullscreen(_textures.get("tunnel_far") as Texture2D, Color.WHITE)
	if _hybrid and _viewport != null:
		_draw_fullscreen(_viewport.get_texture(), Color(1.0, 1.0, 1.0, _blend))
	else:
		_draw_rings()
	_draw_entities()
	_draw_ship()
	_draw_reticle()


func _load_textures() -> void:
	_textures.clear()
	_load_texture("tunnel_far", FAR_TEXTURE)
	for index in RING_TEXTURES.size():
		_load_texture("ring_%d" % index, RING_TEXTURES[index])
	for pose: StringName in SHIP_POSES:
		_load_texture(String(pose), ART_ROOT + "ship/%s.png" % pose)
	for kind: StringName in ENTITY_TEXTURES:
		_load_texture(String(kind), String(ENTITY_TEXTURES[kind]))


func _load_texture(key: String, path: String) -> void:
	if ResourceLoader.exists(path):
		_textures[key] = load(path) as Texture2D


func _setup_hybrid() -> void:
	_clear_hybrid()
	var renderer: String = str(RenderingServer.get_current_rendering_method())
	if renderer not in SUPPORTED_3D_RENDERERS or not ResourceLoader.exists(TUNNEL_SEGMENT):
		return
	var scene: PackedScene = load(TUNNEL_SEGMENT) as PackedScene
	if scene == null:
		return
	_viewport = SubViewport.new()
	_viewport.name = "TunnelEnvironment"
	_viewport.size = Vector2i(int(projector.viewport_size.x), int(projector.viewport_size.y))
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var root := Node3D.new()
	_viewport.add_child(root)
	_camera = Camera3D.new()
	_camera.rotation.y = PI
	_camera.near = projector.near_plane
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = projector.fov_degrees
	root.add_child(_camera)
	_camera.current = true
	for index in RING_COUNT:
		var segment: Node3D = scene.instantiate() as Node3D
		if segment == null:
			continue
		root.add_child(segment)
		segment.position.z = float(index + 1) * RING_SPACING
		_segments.append(segment)
	_hybrid = not _segments.is_empty()
	if not _hybrid:
		_clear_hybrid()


func _clear_hybrid() -> void:
	_segments.clear()
	_camera = null
	if is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_hybrid = false


func _update_environment() -> void:
	if _camera != null:
		var follow: float = 0.0 if _reduced_motion else CAMERA_FOLLOW
		_camera.position.x = _player.x * follow
		_camera.position.y = _player.y * follow
	var phase: float = fposmod(_distance, RING_SPACING)
	for index in _segments.size():
		var depth: float = float(index + 1) * RING_SPACING - phase
		if depth < MIN_RING_DEPTH:
			depth += float(RING_COUNT) * RING_SPACING
		_segments[index].position.z = depth


func _draw_fullscreen(texture: Texture2D, tint: Color) -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, projector.viewport_size), false, tint)


func _draw_rings() -> void:
	var phase: float = fposmod(_distance, RING_SPACING)
	var cycle: int = int(floor(_distance / RING_SPACING))
	for index in range(RING_COUNT - 1, -1, -1):
		var depth: float = float(index + 1) * RING_SPACING - phase
		if depth < MIN_RING_DEPTH:
			continue
		var projected: Dictionary = projector.project(Vector3(0.0, 0.0, depth))
		var radius: float = projector.projected_radius(RING_RADIUS, depth)
		var center: Vector2 = projected["screen"]
		var texture: Texture2D = _textures.get("ring_%d" % ((index + cycle) % 2)) as Texture2D
		if texture != null:
			draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
				false, Color(1.0, 1.0, 1.0, _blend))


func _draw_entities() -> void:
	if _space == null:
		return
	var entries: Array = []
	for slot in _space.count:
		var entity_id: int = _space.ids[slot]
		entries.append({"id": entity_id, "position": _space.positions[slot], "slot": slot})
	for entry: Dictionary in DepthProjector.depth_sort(entries):
		var at: Vector3 = entry["position"]
		var slot: int = entry["slot"]
		if not projector.is_visible(at, _space.radii[slot] * ENTITY_VISUAL_SCALE):
			continue
		var kind: StringName = _entity_kinds.get(int(entry["id"]), &"drone")
		var texture: Texture2D = _textures.get(String(kind)) as Texture2D
		if texture == null:
			continue
		var projected: Dictionary = projector.project(at)
		var radius: float = projector.projected_radius(_space.radii[slot] * ENTITY_VISUAL_SCALE, at.z)
		var center: Vector2 = projected["screen"]
		draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
			false, Color(1.0, 1.0, 1.0, _blend))


func _draw_ship() -> void:
	var texture: Texture2D = _textures.get(String(_bank_pose), _textures.get("ship_rear")) as Texture2D
	if texture == null:
		return
	var projected: Dictionary = projector.project(_player)
	var center: Vector2 = projected["screen"]
	var radius: float = projector.projected_radius(SHIP_RADIUS, _player.z)
	draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
		false, Color(1.0, 1.0, 1.0, _blend))


func _draw_reticle() -> void:
	if _blend <= 0.0:
		return
	var color := Color(RETICLE_COLOR, RETICLE_COLOR.a * _blend)
	draw_arc(_reticle, RETICLE_RADIUS, 0.0, TAU, 32, color, 2.0, true)
	draw_line(_reticle + Vector2(-RETICLE_ARM, 0.0), _reticle + Vector2(-RETICLE_RADIUS, 0.0), color, 2.0, true)
	draw_line(_reticle + Vector2(RETICLE_RADIUS, 0.0), _reticle + Vector2(RETICLE_ARM, 0.0), color, 2.0, true)
	draw_line(_reticle + Vector2(0.0, -RETICLE_ARM), _reticle + Vector2(0.0, -RETICLE_RADIUS), color, 2.0, true)
	draw_line(_reticle + Vector2(0.0, RETICLE_RADIUS), _reticle + Vector2(0.0, RETICLE_ARM), color, 2.0, true)
