class_name DepthProjector
extends RefCounted

const DEFAULT_VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const DEFAULT_FOV_DEGREES: float = 60.0
const DEFAULT_HORIZON: float = 0.5
const DEFAULT_NEAR_PLANE: float = 0.05
const MIN_FOV_DEGREES: float = 1.0
const MAX_FOV_DEGREES: float = 179.0
const MIN_POSITIVE_DEPTH: float = 0.000001

var viewport_size: Vector2
var fov_degrees: float
var focal_length: float
var horizon: float
var near_plane: float
var cull_margin: float = 0.0
## World-space camera elevation, shared by hull, sights and hit silhouettes.
var camera_offset := Vector2.ZERO


func _init(p_viewport_size: Vector2 = DEFAULT_VIEWPORT_SIZE, p_fov_degrees: float = DEFAULT_FOV_DEGREES,
		p_focal_length: float = 0.0, p_horizon: float = DEFAULT_HORIZON,
		p_near_plane: float = DEFAULT_NEAR_PLANE) -> void:
	viewport_size = Vector2(maxf(1.0, p_viewport_size.x), maxf(1.0, p_viewport_size.y))
	fov_degrees = clampf(p_fov_degrees, MIN_FOV_DEGREES, MAX_FOV_DEGREES)
	focal_length = maxf(0.0, p_focal_length)
	horizon = clampf(p_horizon, 0.0, 1.0)
	near_plane = maxf(MIN_POSITIVE_DEPTH, p_near_plane)


func focal_pixels() -> float:
	if focal_length > 0.0:
		return focal_length
	var fov_radians: float = deg_to_rad(clampf(fov_degrees, MIN_FOV_DEGREES, MAX_FOV_DEGREES))
	return viewport_size.x * 0.5 / tan(fov_radians * 0.5)


func principal_point() -> Vector2:
	return Vector2(viewport_size.x * 0.5, viewport_size.y * horizon)


func project(pos: Vector3) -> Dictionary:
	var scale: float = 0.0
	var screen: Vector2 = principal_point()
	var visible: bool = false
	if absf(pos.z) > MIN_POSITIVE_DEPTH:
		scale = focal_pixels() / pos.z
		screen = principal_point() + Vector2(pos.x - camera_offset.x, camera_offset.y - pos.y) * scale
		visible = pos.z >= near_plane and _point_in_frustum(screen)
	return {"screen": screen, "scale": scale, "visible": visible}


func unproject(screen: Vector2, z: float) -> Vector3:
	assert(z > 0.0, "DepthProjector.unproject requires positive depth")
	var focal: float = focal_pixels()
	var center: Vector2 = principal_point()
	return Vector3((screen.x - center.x) * z / focal + camera_offset.x,
		(center.y - screen.y) * z / focal + camera_offset.y, z)


func projected_radius(radius: float, z: float) -> float:
	if z <= 0.0:
		return 0.0
	return maxf(0.0, radius) * focal_pixels() / z


func projected_rect(pos: Vector3, half_size: Vector2) -> Rect2:
	var projected: Dictionary = project(pos)
	var center: Vector2 = projected["screen"]
	var scale: float = absf(float(projected["scale"]))
	var half := Vector2(absf(half_size.x), absf(half_size.y)) * scale
	return Rect2(center - half, half * 2.0)


func is_visible(pos: Vector3, radius: float = 0.0) -> bool:
	if pos.z < near_plane:
		return false
	var projected: Dictionary = project(pos)
	if radius <= 0.0:
		return bool(projected["visible"])
	var center: Vector2 = projected["screen"]
	var screen_radius: float = projected_radius(radius, pos.z)
	var frame := Rect2(Vector2.ZERO, viewport_size).grow(cull_margin)
	var sprite_rect := Rect2(center - Vector2.ONE * screen_radius, Vector2.ONE * screen_radius * 2.0)
	return frame.intersects(sprite_rect, true)


static func depth_sort(entries: Array) -> Array:
	var sorted: Array = entries.duplicate()
	for index in range(1, sorted.size()):
		var item: Dictionary = sorted[index]
		var previous: int = index - 1
		while previous >= 0 and _depth_before(item, sorted[previous]):
			sorted[previous + 1] = sorted[previous]
			previous -= 1
		sorted[previous + 1] = item
	return sorted


static func _depth_before(a: Dictionary, b: Dictionary) -> bool:
	var a_pos: Vector3 = a.get("position", Vector3.ZERO)
	var b_pos: Vector3 = b.get("position", Vector3.ZERO)
	if a_pos.z != b_pos.z:
		return a_pos.z > b_pos.z
	return int(a.get("id", 0)) < int(b.get("id", 0))


func _point_in_frustum(screen: Vector2) -> bool:
	return Rect2(Vector2.ZERO, viewport_size).grow(cull_margin).has_point(screen)
