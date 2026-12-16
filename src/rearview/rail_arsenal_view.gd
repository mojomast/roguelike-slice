class_name RailArsenalView
extends RefCounted
## Perspective rendering only. Beam ribbons taper in depth, moving rounds
## retain their side-view sprite and tint, and all damage stays in RailWeapons.

var _sprites: Dictionary = {}
var _order: Array[Dictionary] = []
var _weave: RailWeaveCanvas
var _main_look: WeaveLook
var _look_signature := ""
var _looks: Dictionary = {}
var _trails := RailTrailView.new()


func draw(view: Node2D, projector: DepthProjector, weapons: RailWeapons, reduced: bool) -> void:
	if not is_instance_valid(_weave):
		_weave = RailWeaveCanvas.new()
		_weave.z_index = 1
		view.add_child(_weave)
	var intensity := VFX.weave.preference.level if VFX.weave != null else 2
	_weave.begin(weapons.clock, reduced, not reduced and intensity == 2)
	_trails.sample(weapons.primitives, weapons.clock)
	_trails.draw(view, projector, weapons.clock)
	if weapons.main != null:
		var recipe := weapons.fusion.recipe.id if weapons.fusion.recipe != null else &""
		var signature := String(weapons.main.id) + weapons.weave.signature() + String(recipe)
		if signature != _look_signature:
			_look_signature = signature
			_main_look = WeaveLook.resolve(weapons.main.id, PackedStringArray(weapons.weave.ids()), recipe)
	_order.assign(weapons.primitives)
	_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.position.z > b.position.z)
	for p in _order:
		if p.delay > 0.0 or p.position.z < 0.3:
			continue
		var color: Color = p.color
		var look := resolved_look(p.get("look", {}))
		var styled := look != null and intensity > 0
		var alpha := clampf(1.0 - float(p.age) / maxf(0.0001, float(p.life)), 0.0, 1.0)
		match p.kind:
			&"construct":
				_construct(view, projector, p, color)
			&"bullet", &"weave", &"missile":
				if not projector.is_visible(p.position, p.radius):
					continue
				var radius := maxf(p.radius, p.size.y * 0.5)
				if p.kind != &"weave" or not styled:
					round_shot(view, projector, p.position, p.velocity, radius, color, p.asset_key)
				if styled:
					var point: Vector2 = projector.project(p.position).screen
					var previous: Vector2 = projector.project(p.previous).screen
					var scale := clampf(projector.projected_radius(RailWeaponSpace.UNITS, p.position.z), 0.35, 1.2)
					WeaveStrokes.dart(_weave, look, point, (point - previous).angle(), scale, p.kind == &"weave")
			&"beam", &"rail":
				if styled:
					color *= look.head.lerp(Color.WHITE, 0.33)
				color.a *= 1.0 if p.continuous else alpha
				ribbon(view, projector, p.from, p.to, p.width * 0.5, color, p.asset_key)
			&"ripple":
				if styled:
					color *= look.head.lerp(Color.WHITE, 0.33)
				ring(view, projector, p.position, p.radius, color, p.side, p.up)
			&"arc":
				for i in range(1, p.points.size()):
					var start: Vector2 = projector.project(p.points[i - 1]).screen
					var end: Vector2 = projector.project(p.points[i]).screen
					if styled:
						WeaveStrokes.link(_weave, look, start, end, alpha)
					else:
						view.draw_line(start, end, Color(color, alpha), 2.0, true)
			&"option":
				round_shot(view, projector, p.position, Vector3.ZERO, p.radius, color, "option")
			&"charge":
				var centre: Vector2 = projector.project(p.position).screen
				var radius := projector.projected_radius(p.radius, p.position.z)
				view.draw_arc(centre, radius, -PI / 2.0, -PI / 2.0 + TAU * p.progress, 32, color, 3.0, true)
			&"burst", &"muzzle":
				var centre: Vector2 = projector.project(p.position).screen
				var radius := minf(85.0, projector.projected_radius(p.radius, p.position.z))
				if p.kind == &"burst":
					ring(view, projector, p.position, p.radius * (1.0 + p.age * 2.0), Color(color, alpha))
				if not reduced:
					view.draw_circle(centre, radius * alpha * 0.5, Color(color, alpha * 0.25))
				var animated := false
				for block: Dictionary in p.get("effect", {}).get("blocks", []):
					if block.block != &"flipbook":
						continue
					animated = true
					var local_age := float(p.age) - float(block.delay)
					var span := float(block.params.get("duration", p.life))
					if local_age < 0.0 or local_age >= span:
						continue
					var scale := lerpf(float(block.params.get("scale_from", 1.0)), float(block.params.get("scale_to", 1.0)), local_age / span)
					var size := projector.projected_radius(float(block.params.get("size", 30.0)) * RailWeaponSpace.UNITS * 0.5, p.position.z)
					flipbook(view, centre, minf(120, size * scale), block.params.get("key", ""), local_age, span, Color(color, alpha))
				if not animated:
					flipbook(view, centre, radius, p.asset_key, p.age, p.life, Color(color, alpha))
	if intensity > 0 and _main_look != null and not weapons.primitives.is_empty() and (reduced or fposmod(weapons.clock, 0.48) < 0.12):
		var at: Vector2 = projector.project(weapons.mode.player_position + Vector3(0, 0, 1)).screen
		if _main_look.combo != &"":
			WeaveSigils.draw(_weave, &"combo", _main_look.combo, at, 26, 0.0 if reduced else fposmod(weapons.clock, 1.0),
				Color(_main_look.head, 0.65), Color(_main_look.tail, 0.65))
		if _main_look.recipe != &"":
			WeaveSigils.draw(_weave, &"recipe", _main_look.recipe, at, 38, 0.0 if reduced else fposmod(weapons.clock, 1.0),
				Color(_main_look.head, 0.4), Color(_main_look.tail, 0.4))
	_order.clear()
	_weave.submit()


func _construct(view: Node2D, projector: DepthProjector, p: Dictionary, tint: Color) -> void:
	var centre: Vector2 = projector.project(p.position).screen
	var kind := StringName(p.cause.effect_id)
	if p.from != p.to:
		ribbon(view, projector, p.from, p.to, float(p.width) * 0.5, Color(tint, 0.65))
	if kind == &"plane_telegraph":
		return
	var size := clampf(projector.projected_radius(p.radius, p.position.z), 3.0, 140.0)
	var sides := 3 if kind == &"prism" else 4 if kind == &"anchor" else 36
	view.draw_arc(centre, size, -PI * 0.5, PI * 1.5, sides + 1, Color(tint, 0.8), 2.0, true)
	if kind in [&"orbit", &"orbital_construct", &"well_spawn"]:
		view.draw_circle(centre, minf(5.0, size * 0.5), tint)


func resolved_look(data: Dictionary) -> WeaveLook:
	if data.is_empty():
		return _main_look
	var key := "%s:%s:%s:%s:%s" % [data.gun, data.signature, data.recipe, data.head, data.tail]
	if not _looks.has(key):
		if _looks.size() >= 64:
			_looks.clear()
		var look := WeaveLook.new()
		for field: String in ["gun", "teeth", "fan", "length", "shapes", "motions", "impacts",
				"elements", "head", "tail", "spark", "combo", "recipe", "valid"]:
			look.set(field, data[field])
		_looks[key] = look
	return _looks[key]


func flipbook(view: Node2D, at: Vector2, radius: float, key: String, age: float, life: float, tint: Color) -> void:
	if key.is_empty():
		return
	var entry := sprite(key)
	if entry.is_empty():
		return
	var frame := mini(int(entry.frames) - 1, int(age / maxf(life, 0.001) * int(entry.frames)))
	var size: Vector2 = entry.frame_size
	view.draw_texture_rect_region(entry.texture, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2),
		Rect2(Vector2(size.x * frame, 0), size), tint)


func sprite(key: String) -> Dictionary:
	if not _sprites.has(key):
		_sprites[key] = SkinLibrary.lookup(key)
	return _sprites[key]


func ribbon(view: Node2D, projector: DepthProjector, a: Vector3, b: Vector3, radius: float, tint: Color, key := "") -> void:
	if a.z < 0.2 or b.z < 0.2:
		return
	var start: Vector2 = projector.project(a).screen
	var end: Vector2 = projector.project(b).screen
	var direction := (end - start).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	var side := direction.orthogonal()
	# Depth still tapers the ribbon, but close-camera bloom must not become
	# a solid cone hiding a target. The thin white core remains readable.
	var w1 := clampf(projector.projected_radius(radius, a.z) * 0.4, 1.5, 12.0)
	var w2 := clampf(projector.projected_radius(radius, b.z) * 0.4, 0.7, 5.0)
	for glow in [3.5, 1.3, 0.35]:
		var points := PackedVector2Array([start - side * w1 * glow, end - side * w2 * glow,
			end + side * w2 * glow, start + side * w1 * glow])
		var color := Color(tint, tint.a * (0.1 if glow > 2.0 else 0.75))
		if glow < 1:
			color = Color(tint.lerp(Color.WHITE, 0.9), tint.a)
		view.draw_colored_polygon(points, color)
	if not key.is_empty():
		var entry := sprite(key)
		if not entry.is_empty():
			var points := PackedVector2Array([start - side * w1, end - side * w2, end + side * w2, start + side * w1])
			var frames := float(entry.frames)
			view.draw_polygon(points, PackedColorArray([Color(Color.WHITE, tint.a * 0.6)]),
				PackedVector2Array([Vector2(0, 0), Vector2(1.0 / frames, 0), Vector2(1.0 / frames, 1), Vector2(0, 1)]), entry.texture)


func round_shot(view: Node2D, projector: DepthProjector, at: Vector3, velocity: Vector3, radius: float, color: Color, key: String) -> void:
	if at.z <= 0.4:
		return
	var p: Vector2 = projector.project(at).screen
	var back: Vector2 = projector.project(at - velocity * 0.035).screen if at.z - velocity.z * 0.035 > 0.2 else p
	var size := clampf(projector.projected_radius(radius, at.z), 2.5, 26.0)
	view.draw_line(back, p, Color(color, 0.35), size * 2.3, true)
	view.draw_line(back, p, color, size * 0.8, true)
	var entry := sprite(key)
	if not entry.is_empty():
		var rect := Rect2(Vector2.ZERO, entry.frame_size)
		var aspect: float = rect.size.x / maxf(1.0, rect.size.y)
		var drawn := Vector2(size * maxf(1.2, aspect), size)
		view.draw_set_transform(p, (p - back).angle())
		view.draw_texture_rect_region(entry.texture, Rect2(-drawn, drawn * 2), rect, color)
		view.draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		view.draw_circle(p, size, color)
	view.draw_circle(p, maxf(1.0, size * 0.25), Color.WHITE)


func ring(view: Node2D, projector: DepthProjector, at: Vector3, radius: float, tint: Color,
		side := Vector3.RIGHT, up := Vector3.UP) -> void:
	if at.z <= 0.2:
		return
	var points := PackedVector2Array()
	for i in 49:
		var p := at + (side * cos(TAU * i / 48) + up * sin(TAU * i / 48)) * radius
		if p.z < 0.3:
			return
		points.append(projector.project(p).screen)
	view.draw_polyline(points, Color(tint, tint.a * 0.14), 11.0, true)
	view.draw_polyline(points, tint, 3.0, true)
	view.draw_polyline(points, tint.lerp(Color.WHITE, 0.7), 1.2, true)
