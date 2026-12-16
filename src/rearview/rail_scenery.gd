class_name RailScenery
extends RefCounted
## Cosmetic rail architecture. Draws in the caller's transform; all moving
## surfaces share the gameplay projector's focal length and positive-z space.

const BAY_LENGTH: float = 7.0
const FAR_DEPTH: float = 56.0
const NEAR_DEPTH: float = 0.9
const BAY_COUNT: int = 9
const RAIL_CORNERS: Array[int] = [2, 3, 6, 7]
const SIDES: Array[int] = [-1, 1]
const THEMES: Dictionary = {
	"neon_reef": [Color("071525"), Color("112e46"), Color("123445"), Color("439aab"), Color("ac779b")],
	"iron_lattice": [Color("080e16"), Color("283745"), Color("233540"), Color("7c9daa"), Color("c29250")],
	"crimson_vein": [Color("180b16"), Color("41212e"), Color("482333"), Color("b4687a"), Color("bca388")],
	"cel_shock": [Color("110e25"), Color("30254d"), Color("39305a"), Color("7c8cb8"), Color("ba9f67")],
	"hive_forge": [Color("091510"), Color("28392e"), Color("304338"), Color("83a883"), Color("bf905e")],
}
const ART_KEYS: Array[String] = [
	"tunnel_far", "tunnel_ring_a", "tunnel_ring_b", "upper_sky_far", "upper_cloud_layer",
	"open_far", "open_parallax", "conduit_far", "conduit_ring_a", "conduit_ring_b",
	"enclosed_far", "enclosed_ring_a", "enclosed_ring_b", "maint_far", "maint_ring_a",
	"maint_ring_b", "route_far", "route_ring_a", "route_ring_b",
]

var _theme: String = "neon_reef"
var _textures: Dictionary = {}
var _routes: Dictionary = {}
var _dark: Color
var _body: Color
var _mist: Color
var _light: Color
var _warm: Color
var _haze: GradientTexture2D
var _corners := PackedVector2Array()
var _near := PackedVector2Array()
var _far := PackedVector2Array()
var _quad := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _uv := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _view: Node2D
var _focal: float = 1.0
var _center := Vector2.ZERO
var _camera := Vector2.ZERO


func setup(theme: String, art: SkinDef) -> void:
	_theme = theme if THEMES.has(theme) else "neon_reef"
	var colors: Array = THEMES[_theme]
	_dark = colors[0]
	_body = colors[1]
	_mist = colors[2]
	_light = colors[3]
	_warm = colors[4]
	_textures.clear()
	for key: String in ART_KEYS:
		_textures[key] = art.lookup(key).get("texture") if art != null else null
	var bevel: float = 0.60 if _theme == "crimson_vein" else 0.64
	_corners = PackedVector2Array([Vector2(-bevel, 1), Vector2(bevel, 1),
		Vector2(1, bevel), Vector2(1, -bevel), Vector2(bevel, -1),
		Vector2(-bevel, -1), Vector2(-1, -bevel), Vector2(-1, bevel)])
	_near.resize(8)
	_far.resize(8)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_haze = GradientTexture2D.new()
	_haze.gradient = gradient
	_haze.width = 128
	_haze.height = 128
	_haze.fill = GradientTexture2D.FILL_RADIAL
	_haze.fill_from = Vector2(0.5, 0.5)
	_haze.fill_to = Vector2(0.5, 1.0)
	_routes.clear()
	for route: String in ["", "upper_reef", "storm_conduit", "maintenance"]:
		_routes[route] = _route_keys(route)


func draw(view: Node2D, projector: DepthProjector, distance: float,
		_player: Vector3, route: String, reduced: bool) -> void:
	if projector == null or _corners.is_empty():
		return
	_view = view
	_focal = projector.focal_pixels()
	_center = projector.principal_point()
	_camera = projector.camera_offset
	var travel: float = distance * (0.28 if reduced else 1.0)
	var half: Vector2 = passage_half_size(route)
	var open: bool = route == "upper_reef"
	var maintenance: bool = route == "maintenance"
	var keys: PackedStringArray = route_keys(route)
	var vista: Texture2D = _texture(keys[0], "tunnel_far")
	var wall: Texture2D = _texture("tunnel_far") if open else vista
	_backdrop(projector.viewport_size, vista, _texture(keys[3]), open, reduced, travel)
	var cycle: int = floori(travel / BAY_LENGTH)
	for index in range(BAY_COUNT - 1, -1, -1):
		var depths: Vector2 = bay_depths(index, travel, maxf(NEAR_DEPTH, projector.near_plane))
		if depths.y <= depths.x:
			continue
		var cell: int = cycle + index
		var front: float = float(cell) * BAY_LENGTH - travel
		for corner in 8:
			_near[corner] = _project(_corners[corner] * half, depths.x)
			_far[corner] = _project(_corners[corner] * half, depths.y)
		# Group material passes within each depth bay for Compatibility batching.
		for pass_index in 2:
			for edge in 8:
				if open and (edge < 3 or edge > 5):
					continue
				_wall(depths, wall, edge, cell, front, pass_index == 1)
		# Four fixed longitudinal rails give speed without a full wireframe grid.
		for corner: int in RAIL_CORNERS:
			if open and corner != 3 and corner != 6:
				continue
			var at: Vector2 = _corners[corner] * half * 0.985
			_strip(at - Vector2(0.018, 0), at + Vector2(0.018, 0), depths,
				(_warm if maintenance else _light).darkened(0.35))
		if front < maxf(NEAR_DEPTH, projector.near_plane) or front > FAR_DEPTH - 2.0:
			continue
		if cell % 2 == 0 or maintenance:
			var frame: Texture2D = _texture(keys[1 + posmod(floori(float(cell) * 0.5), 2)], "tunnel_ring_a")
			_portal(half, front, frame, open, maintenance)
	_view = null


static func passage_half_size(route: String) -> Vector2:
	match route:
		"upper_reef": return Vector2(5.2, 3.1)
		"maintenance": return Vector2(3.35, 2.2)
		_: return Vector2(3.8, 2.55)


## Clip whole bays instead of wrapping a near plane into the distant scenery.
static func bay_depths(index: int, distance: float, near: float = NEAR_DEPTH) -> Vector2:
	var start: float = float(index) * BAY_LENGTH - fposmod(distance, BAY_LENGTH)
	return Vector2(maxf(near, start), minf(FAR_DEPTH, start + BAY_LENGTH))


func route_keys(route: String) -> PackedStringArray:
	return _routes[route] if _routes.has(route) else _routes[""]


func _route_keys(route: String) -> PackedStringArray:
	var reef: bool = _theme == "neon_reef"
	match route:
		"upper_reef":
			return PackedStringArray(["upper_sky_far" if reef else "open_far", "tunnel_ring_a",
				"tunnel_ring_b", "upper_cloud_layer" if reef else "open_parallax"])
		"storm_conduit":
			var prefix: String = "conduit" if reef else "enclosed"
			return PackedStringArray([prefix + "_far", prefix + "_ring_a", prefix + "_ring_b", ""])
		"maintenance":
			var prefix: String = "maint" if reef else "route"
			return PackedStringArray([prefix + "_far", prefix + "_ring_a", prefix + "_ring_b", ""])
		_: return PackedStringArray(["tunnel_far", "tunnel_ring_a", "tunnel_ring_b", ""])


func _texture(key: String, fallback: String = "") -> Texture2D:
	var texture: Texture2D = _textures.get(key) as Texture2D
	return texture if texture != null else _textures.get(fallback) as Texture2D


func _project(point: Vector2, depth: float) -> Vector2:
	var offset: Vector2 = (point - _camera) * (_focal / depth)
	return _center + Vector2(offset.x, -offset.y)


func _fog(color: Color, depth: float) -> Color:
	return color.lerp(_mist, smoothstep(10.0, FAR_DEPTH, depth) * 0.88)


func _backdrop(size: Vector2, texture: Texture2D, layer: Texture2D,
		open: bool, reduced: bool, travel: float) -> void:
	_view.draw_rect(Rect2(Vector2.ZERO, size), _dark)
	var drift: Vector2 = Vector2(-_camera.x, _camera.y) * 22.0
	if texture != null:
		_view.draw_texture_rect(texture, Rect2(size * -0.04 + drift, size * 1.08), false,
			Color(0.32, 0.36, 0.41) if open else Color(0.17, 0.20, 0.24))
	if open and layer != null:
		var scale: float = 1.18 if reduced else 1.18 + sin(travel * 0.014) * 0.035
		_view.draw_texture_rect(layer, Rect2(size * (1.0 - scale) * 0.5 + drift * 2.0,
			size * scale), false, Color(0.36, 0.39, 0.44))
	# The distant opening is diffuse, leaving hostile silhouettes and the reticle crisp.
	var haze_size: Vector2 = size * Vector2(0.56, 0.7)
	_view.draw_texture_rect(_haze, Rect2(_center - haze_size * 0.5, haze_size), false, Color(_mist, 0.65))


func _strip(a: Vector2, b: Vector2, depths: Vector2, color: Color) -> void:
	_quad[0] = _project(a, depths.x)
	_quad[1] = _project(b, depths.x)
	_quad[2] = _project(b, depths.y)
	_quad[3] = _project(a, depths.y)
	_colors[0] = _fog(color, depths.x)
	_colors[1] = _colors[0]
	_colors[2] = _fog(color, depths.y)
	_colors[3] = _colors[2]
	_view.draw_polygon(_quad, _colors)


func _wall(depths: Vector2, texture: Texture2D, edge: int, cell: int,
		front: float, textured: bool) -> void:
	var next: int = (edge + 1) % 8
	_quad[0] = _near[edge]
	_quad[1] = _near[next]
	_quad[2] = _far[next]
	_quad[3] = _far[edge]
	if not textured:
		var shade: float = 0.12 if edge >= 1 and edge <= 3 else 0.30
		var color: Color = _body.darkened(shade + float(posmod(cell, 2)) * 0.06)
		_colors[0] = _fog(color, depths.x)
		_colors[1] = _colors[0]
		_colors[2] = _fog(color, depths.y)
		_colors[3] = _colors[2]
		_view.draw_polygon(_quad, _colors)
		return
	if texture == null:
		return
	# Use the outer architecture of the existing painting as material, never its
	# baked vanishing point. Short z bays keep affine texture distortion bounded.
	var ua: Vector2 = Vector2(_corners[edge].x, -_corners[edge].y).normalized()
	var ub: Vector2 = Vector2(_corners[next].x, -_corners[next].y).normalized()
	var near_uv: float = lerpf(0.48, 0.30, (depths.x - front) / BAY_LENGTH)
	var far_uv: float = lerpf(0.48, 0.30, (depths.y - front) / BAY_LENGTH)
	_uv[0] = Vector2(0.5, 0.5) + ua * near_uv
	_uv[1] = Vector2(0.5, 0.5) + ub * near_uv
	_uv[2] = Vector2(0.5, 0.5) + ub * far_uv
	_uv[3] = Vector2(0.5, 0.5) + ua * far_uv
	for vertex in 4:
		var depth: float = depths.x if vertex < 2 else depths.y
		_colors[vertex] = Color(0.48, 0.49, 0.52, 0.58 * (1.0 - smoothstep(8, FAR_DEPTH, depth)))
	_view.draw_polygon(_quad, _colors, _uv, texture)


func _portal(half: Vector2, depth: float, texture: Texture2D, open: bool, maintenance: bool) -> void:
	for pass_index in 2:
		if pass_index == 1 and texture == null:
			continue
		for edge in 8:
			if open and (edge < 3 or edge > 5):
				continue
			var a: Vector2 = _corners[edge] * half
			var b: Vector2 = _corners[(edge + 1) % 8] * half
			# A recessed throat and a broad front face read as solid architecture.
			if pass_index == 0:
				_strip(a * 0.94, b * 0.94, Vector2(depth, depth + 0.48), _body.darkened(0.55))
			_quad[0] = _project(a * 1.015, depth)
			_quad[1] = _project(b * 1.015, depth)
			_quad[2] = _project(b * 0.94, depth)
			_quad[3] = _project(a * 0.94, depth)
			if pass_index == 0:
				_colors.fill(_fog(_body.lightened(0.06), depth))
				_view.draw_polygon(_quad, _colors)
			else:
				var ua: Vector2 = Vector2(_corners[edge].x, -_corners[edge].y).normalized()
				var ub: Vector2 = Vector2(_corners[(edge + 1) % 8].x, -_corners[(edge + 1) % 8].y).normalized()
				_uv[0] = Vector2(0.5, 0.5) + ua * 0.49
				_uv[1] = Vector2(0.5, 0.5) + ub * 0.49
				_uv[2] = Vector2(0.5, 0.5) + ub * 0.36
				_uv[3] = Vector2(0.5, 0.5) + ua * 0.36
				_colors.fill(Color(0.68, 0.68, 0.68, 1.0 - smoothstep(12, FAR_DEPTH, depth)))
				_view.draw_polygon(_quad, _colors, _uv, texture)
	for side: int in SIDES:
		var at := Vector2(half.x * 0.94 * side, -half.y * 0.63 if open else half.y * 0.30)
		_lamp(at, depth, _warm if maintenance else _light)


func _lamp(at: Vector2, depth: float, color: Color) -> void:
	var center: Vector2 = _project(at, depth)
	var size: Vector2 = Vector2(0.055, 0.27) * (_focal / depth)
	var strength: float = 1.0 - smoothstep(12.0, FAR_DEPTH, depth)
	_view.draw_texture_rect(_haze, Rect2(center - size * 3.0, size * 6.0), false, Color(color, strength * 0.30))
	_view.draw_rect(Rect2(center - size * 0.5, size), Color(color, strength))
