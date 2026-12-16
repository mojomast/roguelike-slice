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
var flight: CampaignFlight
var weapons: RailWeapons
var side_anchor := Vector2(640, 360)
var health := 0
var points := 0
var seconds := 0
var hit := 0.0
var _art: SkinDef
var _enabled: bool = false
var _hybrid: bool = false
var _textures: Dictionary = {}
var _actors := RailActorView.new()
var _arsenal_view := RailArsenalView.new()
var _scenery := RailScenery.new()
var _cockpit: Node2D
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
	if _cockpit == null:
		_cockpit = Node2D.new()
		_cockpit.z_index = 2
		_cockpit.draw.connect(_draw_cockpit)
		add_child(_cockpit)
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
	if flight != null:
		modulate.a = _blend if reduced_motion else smoothstep(0.24, 0.82, _blend)
	_update_environment()
	queue_redraw()
	_cockpit.queue_redraw()


func is_render_enabled() -> bool:
	return _enabled


func is_hybrid() -> bool:
	return _hybrid


func _draw() -> void:
	if not _enabled or projector == null:
		return
	var orbit := flight != null and not _reduced_motion and _blend < 1.0
	var centre := projector.viewport_size * 0.5
	var bank := sin(PI * _blend)
	if orbit:
		# The far wall barely rolls, while the near hoops turn edge-on.
		var far_transform := Transform2D(-0.08 * bank, Vector2.ZERO).scaled(Vector2.ONE * (1.0 + bank * 0.26))
		far_transform.origin = centre - far_transform * centre
		draw_set_transform_matrix(far_transform)
	if flight == null:
		_draw_fullscreen(_textures.get("tunnel_far") as Texture2D, Color.WHITE)
	if orbit:
		var aperture := Transform2D(-bank * 0.32, Vector2.ZERO).scaled(Vector2(1.0 - 0.54 * bank, 1.0 + 0.34 * bank))
		aperture.origin = side_anchor.lerp(centre, _blend) - aperture * centre
		draw_set_transform_matrix(aperture)
	if flight != null:
		_scenery.draw(self, projector, _distance, _player, flight.route, _reduced_motion)
	elif _hybrid and _viewport != null:
		_draw_fullscreen(_viewport.get_texture(), Color(1.0, 1.0, 1.0, _blend))
	else:
		_draw_rings()
	if orbit:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		_draw_wake(centre, bank)
	_draw_entities()
	if weapons != null:
		_arsenal_view.draw(self, projector, weapons, _reduced_motion)


func _draw_cockpit() -> void:
	_draw_ship(_cockpit)
	_draw_reticle(_cockpit)
	if flight != null and not flight.prompt.is_empty():
		_draw_instruments(_cockpit)


func _load_textures() -> void:
	_textures.clear()
	if flight != null:
		_art = CampaignFlight.art_set(flight.theme.art)
		_scenery.setup(flight.theme.art, _art)
		for key in ["tunnel_far", "tunnel_ring_a", "tunnel_ring_b", "upper_sky_far", "open_far",
				"maint_far", "conduit_far", "enclosed_far", "route_ring_a", "route_ring_b",
				"conduit_ring_a", "conduit_ring_b", "maint_ring_a", "maint_ring_b",
				"miniboss_idle", "miniboss_weakpoint", "miniboss_windup", "miniboss_damaged",
				"shot_unreflectable", "explosion_small", "player_shot"]:
			_textures[key] = _art.lookup(key).get("texture")
		for pose in SHIP_POSES:
			_textures[pose] = _art.lookup(pose).get("texture")
		for item: Dictionary in flight.plan.spawns:
			if not _textures.has(item.unit) and not item.unit.ends_with("guardian"):
				_textures[item.unit] = _art.lookup(item.unit).get("texture")
		_actors.textures = _textures
		return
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
	if flight != null:
		return # The standalone GLB depicts Neon Reef only. Use authored route rings.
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
	var reef_run: bool = flight != null and flight.theme.art == "neon_reef"
	var phase: float = fposmod(_distance, RING_SPACING)
	var cycle: int = int(floor(_distance / RING_SPACING))
	for index in range(RING_COUNT - 1, -1, -1):
		var depth: float = float(index + 1) * RING_SPACING - phase
		if depth < MIN_RING_DEPTH:
			continue
		var projected: Dictionary = projector.project(Vector3(0.0, 0.0, depth))
		var radius: float = projector.projected_radius(RING_RADIUS, depth)
		var center: Vector2 = projected["screen"]
		if flight != null and not _reduced_motion:
			center += Vector2(-_player.x, _player.y) * (190.0 / depth)
		var texture: Texture2D = _textures.get("ring_%d" % ((index + cycle) % 2)) as Texture2D
		if flight != null:
			var prefix := "tunnel"
			if flight.route == "maintenance":
				prefix = "maint"
			elif flight.route == "storm_conduit":
				prefix = "conduit" if flight.theme.art == "neon_reef" else "route"
			texture = _textures[prefix + ("_ring_a" if (index + cycle) % 2 == 0 else "_ring_b")]
		if texture != null and radius < 1700.0:
			draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
				false, Color(1.0, 1.0, 1.0, _blend * (0.34 if reef_run else 0.86)))


func _draw_entities() -> void:
	if _space == null:
		return
	if flight != null:
		_actors.draw(self, projector, _space, flight, _reduced_motion)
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


func _draw_wake(centre: Vector2, strength: float) -> void:
	var tint := Color(RETICLE_COLOR, strength * 0.7)
	for i in 36:
		var ray := Vector2.from_angle(TAU * i / 36.0 - strength * 0.16)
		var radius := 105.0 + 520.0 * fposmod(_blend * 1.45 + i * 0.618, 1.0)
		draw_line(centre + ray * radius, centre + ray * (radius + 110.0 * strength), tint, 2.0, true)


func _draw_ship(view: Node2D) -> void:
	var texture: Texture2D = _textures.get(String(_bank_pose), _textures.get("ship_rear")) as Texture2D
	if texture == null:
		return
	var projected: Dictionary = projector.project(_player)
	var center: Vector2 = projected["screen"]
	var radius: float = projector.projected_radius(SHIP_RADIUS, _player.z)
	if flight != null and not _reduced_motion and _blend < 1.0:
		var angle := sin(PI * _blend)
		var pivot := side_anchor.lerp(center, smoothstep(0.46, 1.0, _blend))
		view.draw_set_transform(pivot, -0.65 * angle, Vector2(1.0 - 0.52 * angle, 1.0) * (1.0 + angle))
		center = Vector2.ZERO
	view.draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
		false, Color(1.0, 1.0, 1.0, _blend))
	view.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_reticle(view: Node2D) -> void:
	if _blend <= 0.0:
		return
	var color := Color(RETICLE_COLOR, RETICLE_COLOR.a * _blend)
	var label := ""
	if flight != null and _space != null:
		for slot in _space.count:
			var id := _space.ids[slot]
			if not flight.target_hp.has(id):
				continue
			var at := _space.positions[slot]
			var centre: Vector2 = projector.project(at).screen
			var radius := projector.projected_radius(_space.radii[slot], at.z)
			if centre.distance_to(_reticle) <= radius + 10.0:
				var armored: bool = id == flight.guardian_id and flight.sprites[id] != "miniboss_weakpoint"
				color = Palette.GOLD if armored else Color("77ffd8")
				label = "ARMOR" if armored else "%s  •  %dm" % [String(flight.sprites[id]).replace("_", " ").to_upper(), int(at.z - 4)]
				break
	view.draw_arc(_reticle, RETICLE_RADIUS, 0.0, TAU, 32, Color.BLACK, 5.0, true)
	view.draw_circle(_reticle, 2.5, Palette.GOLD)
	view.draw_arc(_reticle, RETICLE_RADIUS, 0.0, TAU, 32, color, 2.0, true)
	view.draw_line(_reticle + Vector2(-RETICLE_ARM, 0.0), _reticle + Vector2(-RETICLE_RADIUS, 0.0), color, 2.0, true)
	view.draw_line(_reticle + Vector2(RETICLE_RADIUS, 0.0), _reticle + Vector2(RETICLE_ARM, 0.0), color, 2.0, true)
	view.draw_line(_reticle + Vector2(0.0, -RETICLE_ARM), _reticle + Vector2(0.0, -RETICLE_RADIUS), color, 2.0, true)
	view.draw_line(_reticle + Vector2(0.0, RETICLE_RADIUS), _reticle + Vector2(0.0, RETICLE_ARM), color, 2.0, true)
	if not label.is_empty():
		view.draw_string(ThemeDB.fallback_font, _reticle + Vector2(-120, 39), label, HORIZONTAL_ALIGNMENT_CENTER, 240, 14, color)


func _draw_instruments(view: Node2D) -> void:
	var font := ThemeDB.fallback_font
	var title := String(flight.theme.art).replace("_", " ").to_upper()
	var text := "%s   /   %02ds     •     HULL %d     •     %08d" % [title, seconds, health, points]
	view.draw_rect(Rect2(280, 115, 720, 55), Color(0.01, 0.02, 0.06, 0.82))
	view.draw_string(font, Vector2(280, 137), text, HORIZONTAL_ALIGNMENT_CENTER, 720, 17, Palette.GOLD)
	view.draw_string(font, Vector2(280, 160), flight.prompt, HORIZONTAL_ALIGNMENT_CENTER, 720, 16)
	if weapons != null and weapons.main != null:
		var gun := weapons.main.display_name.to_upper()
		if weapons.missile != null:
			gun += " + " + weapons.missile.display_name.to_upper()
		gun += "   /   %d OPTIONS" % weapons.options.live.size()
		var combo := weapons.weave.combo()
		view.draw_rect(Rect2(360, 565, 560, 56), Color(0.01, 0.02, 0.06, 0.82))
		view.draw_string(font, Vector2(360, 587), gun, HORIZONTAL_ALIGNMENT_CENTER, 560, 17, RETICLE_COLOR)
		view.draw_string(font, Vector2(360, 608), combo.display_name.to_upper() if combo != null else weapons.weave.compact(),
			HORIZONTAL_ALIGNMENT_CENTER, 560, 14, Palette.GOLD)
	if hit > 0.0:
		view.draw_arc(projector.project(_player).screen, 30, 0, TAU * hit / 0.8, 40, Palette.GOLD, 4.0)
