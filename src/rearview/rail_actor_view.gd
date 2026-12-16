class_name RailActorView
extends RefCounted
## Bounded billboard actors with projected thickness and shared obstacle
## extents. Textures retain the region identity; geometry carries distance.

var textures: Dictionary = {}


func draw(view: Node2D, projector: DepthProjector, space: RailSpace,
		flight: CampaignFlight, reduced: bool) -> void:
	var order: Array[int] = []
	for slot in space.count:
		order.append(slot)
	order.sort_custom(func(a: int, b: int) -> bool: return space.positions[a].z > space.positions[b].z)
	for slot in order:
		var at := space.positions[slot]
		var id := space.ids[slot]
		var unit: String = flight.sprites.get(id, "")
		var tex := textures.get(unit) as Texture2D
		if tex == null or at.z < 2.8 or not projector.is_visible(at, 2.0):
			continue
		var radius := space.radii[slot]
		var centre: Vector2 = projector.project(at).screen
		if unit.begins_with("shot_"):
			_projectile(view, projector, at, space.velocities[slot], unit == "shot_reflectable")
			continue
		var size := RailActorRules.half_size(unit, radius)
		if unit in ["obstacle_pylon", "obstacle_gate"]:
			_obstacle(view, projector, at, size, unit == "obstacle_gate", tex)
			continue
		var r := projector.projected_radius(radius * 1.5, at.z)
		var angle := 0.0 if reduced else clampf(-space.velocities[slot].x * 0.22, -0.32, 0.32)
		var yaw := 1.0 - absf(angle) * 0.65
		var behind: Vector2 = projector.project(at + Vector3(0, 0, 0.65)).screen
		# Engine glow and a darker rear plane make the sprite read as a hull.
		view.draw_circle(behind, r * 0.56, Color(0.04, 0.18, 0.28, 0.5))
		view.draw_line(behind, centre, Color(0.3, 0.85, 1.0, 0.5), r * 0.55, true)
		view.draw_set_transform(centre + Vector2(5, 6), angle, Vector2(yaw, 1))
		view.draw_texture_rect(tex, Rect2(Vector2.ONE * -r, Vector2.ONE * 2 * r), false, Color(0.02, 0.03, 0.08, 0.85))
		view.draw_set_transform(centre, angle, Vector2(yaw, 1))
		var tint := Color.WHITE
		if not reduced and int(flight.hit_ticks.get(id, 0)) > 0:
			tint = Color(1.7, 1.5, 1.3)
		view.draw_texture_rect(tex, Rect2(Vector2.ONE * -r, Vector2.ONE * 2 * r), false, tint)
		view.draw_set_transform_matrix(Transform2D.IDENTITY)
		if flight.target_hp.has(id):
			var windup := flight.winding_up(id, space.tick_count - 1) or unit == "miniboss_windup"
			if windup:
				view.draw_arc(centre, r + 8, 0, TAU, 32, Palette.GOLD, 2.5, true)
			elif int(flight.hit_ticks.get(id, 0)) > 0:
				view.draw_arc(centre, r * 0.4, -0.3, PI + 0.3, 20, Palette.GOLD, 2.0, true)
	_effects(view, projector, flight.effects, reduced)


func _projectile(view: Node2D, projector: DepthProjector, at: Vector3, velocity: Vector3, reflectable: bool) -> void:
	var p: Vector2 = projector.project(at).screen
	var back: Vector2 = projector.project(at - velocity * 0.06).screen
	var r := maxf(4.0, projector.projected_radius(0.16, at.z))
	var color := Palette.GOLD if reflectable else Color("ff547e")
	view.draw_line(back, p, Color(color, 0.45), r * 1.3, true)
	view.draw_circle(p, r + 3.0, Color("080d22"))
	if reflectable:
		view.draw_arc(p, r, 0, TAU, 16, color, 3, true)
	else:
		var points := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p - Vector2(r, 0), p + Vector2(0, -r)])
		view.draw_polyline(points, color, 3, true)
	view.draw_circle(p, r * 0.37, Color.WHITE)


static func quad(projector: DepthProjector, at: Vector3, half: Vector2, depth: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		out.append(projector.project(at + Vector3(p.x * half.x, p.y * half.y, depth)).screen)
	return out


func _obstacle(view: Node2D, projector: DepthProjector, at: Vector3, half: Vector3, gate: bool, tex: Texture2D) -> void:
	var size := Vector2(half.x, half.y)
	var front := quad(projector, at, size, -half.z)
	var rear := quad(projector, at, size, half.z)
	var rim := Color("d3a363")
	for i in 4:
		var j := (i + 1) % 4
		view.draw_colored_polygon(PackedVector2Array([front[i], front[j], rear[j], rear[i]]), Color("283647") if i % 2 else Color("131c30"))
	if gate:
		var opening := quad(projector, at, Vector2.ONE * float(RailActorRules.DATA.data.gate_opening), -half.z)
		var inner := float(RailActorRules.DATA.data.gate_opening) / half.x
		var uv_outer := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
		for i in 4:
			var j := (i + 1) % 4
			var face := PackedVector2Array([front[i], front[j], opening[j], opening[i]])
			view.draw_colored_polygon(face, Color("29485b"))
			var uv := PackedVector2Array([uv_outer[i], uv_outer[j],
				Vector2(0.5, 0.5).lerp(uv_outer[j], inner), Vector2(0.5, 0.5).lerp(uv_outer[i], inner)])
			view.draw_polygon(face, PackedColorArray([Color.WHITE]), uv, tex)
		opening.append(opening[0])
		view.draw_polyline(opening, Color("6dcbbb"), 2.5, true)
	else:
		view.draw_colored_polygon(front, Color("1b324b"))
		var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
		view.draw_polygon(front, PackedColorArray([Color.WHITE]), uv, tex)
	front.append(front[0])
	view.draw_polyline(front, rim, 2, true)


func _effects(view: Node2D, projector: DepthProjector, effects: Array[Dictionary], reduced: bool) -> void:
	for effect in effects:
		var at: Vector3 = effect.at
		if at.z < 0.5:
			continue
		var p: Vector2 = projector.project(at).screen
		var age: float = effect.age
		var alpha := 1.0 - age / 0.55
		var size := projector.projected_radius(0.18 + age * 2.0, at.z)
		var color: Color = effect.color
		var tex := textures.get("explosion_small") as Texture2D
		if tex != null:
			view.draw_texture_rect(tex, Rect2(p - Vector2.ONE * size, Vector2.ONE * 2 * size), false, Color(color, alpha))
		if not reduced:
			for i in 8:
				var ray := Vector2.from_angle(i * 2.4)
				view.draw_line(p + ray * size, p + ray * (size + alpha * 16), Color(color, alpha), 2.0, true)
