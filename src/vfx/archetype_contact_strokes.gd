class_name ArchetypeContactStrokes
extends RefCounted
## Short, world-fixed traces of accepted HP changes. Never allocate an executor
## cause for a hit: instantaneous operations own a (slot, owner, tick, sequence)
## stamp, while longer-lived outputs can also supply their existing cause_id.

const CAPACITY := 16
const MAX_CONTACTS := 8
const JAGS := [0.0, -0.35, 0.25, -0.92, -0.32, 0.7, 0.23, 1.0, -0.65, 0.26, -0.2, 0.0]
var live: Array[Dictionary] = []
var _free: Array[Dictionary] = []


func _init() -> void:
	for i in CAPACITY:
		_free.append({"points": PackedVector2Array(), "hits": PackedVector2Array()})


static func quiet() -> bool:
	return Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()


func _acquire(event: EffectEvent, at: Vector2, end: Vector2, width: float) -> Dictionary:
	if _free.is_empty() or not at.is_finite() or not end.is_finite() or not is_finite(width):
		return {}
	var row: Dictionary = _free.pop_back()
	row.kind = event.effect_id
	row.tick = event.tick
	row.sequence = event.sequence
	row.slot = int(event.payload.get("slot", 0))
	row.owner = int(event.payload.get("owner", 0))
	row.cause_id = int(event.payload.get("cause_id", 0))
	row.pos = at
	row.end = end
	row.width = width
	row.age = 0.0
	row.ttl = 0.32 if event.effect_id == &"compression" else 0.26
	row.hits.clear()
	row.points.clear()
	live.append(row)
	return row


static func _accepted(outcome: Dictionary) -> bool:
	return bool(outcome.get("accepted", false)) and float(outcome.get("damage", 0.0)) > 0.0 \
		and outcome.get("native_position") is Vector2 and (outcome.native_position as Vector2).is_finite()


func region(event: EffectEvent, shape: StringName, outcomes: Array[Dictionary]) -> void:
	if event.cosmetic_only or outcomes.is_empty() or _free.is_empty():
		return
	var data := event.payload
	var start := HorizontalArchetypeOperations.vec(data.get("pos"))
	var end := start
	var width := 0.0
	# Match HorizontalArchetypeOperations.contains. Never extend a ray to an
	# enemy's centre or enlarge the region by its hitbox radius.
	if shape == &"ray" and event.effect_id in [&"compression", &"split_ray"]:
		var aim := HorizontalArchetypeOperations.vec(data.get("aim"), Vector2.RIGHT)
		end += aim.normalized() * clampf(float(data.get("length", 480.0)), 0.0, 2000.0)
		width = maxf(0.0, float(data.get("width", 12.0)))
		if start == end:
			return
	elif shape == &"circle" and event.effect_id in [&"shockwave", &"collapse"]:
		width = maxf(0.0, float(data.get("radius", 0.0))) * 2.0
	else:
		return
	var row: Dictionary = {}
	for result in outcomes:
		if not _accepted(result):
			continue
		if row.is_empty():
			row = _acquire(event, start, end, width)
			if row.is_empty():
				return
		row.hits.append(result.native_position)
		if row.hits.size() >= MAX_CONTACTS:
			break


func direct(event: EffectEvent, outcome: Dictionary) -> void:
	if event.effect_id != &"lightning" or event.cosmetic_only or not _accepted(outcome):
		return
	var start := HorizontalArchetypeOperations.vec(event.payload.get("pos"))
	var end := outcome.native_position as Vector2
	var row := _acquire(event, start, end, 0.0)
	if row.is_empty():
		return
	row.hits.append(end)
	var side := (end - start).normalized().orthogonal() * minf(17.0, start.distance_to(end) * 0.08)
	for i in JAGS.size():
		row.points.append(start.lerp(end, float(i) / (JAGS.size() - 1)) + side * float(JAGS[i]))


func tick(dt: float) -> void:
	for i in range(live.size() - 1, -1, -1):
		live[i].age += dt
		if live[i].age >= live[i].ttl:
			_free.append(live.pop_at(i))


func erase(cause_id: int) -> void:
	if cause_id <= 0:
		return
	for i in range(live.size() - 1, -1, -1):
		if live[i].cause_id == cause_id:
			_free.append(live.pop_at(i))


func clear() -> void:
	_free.append_array(live)
	live.clear()


func draw(view: Node2D, subdued: bool) -> void:
	for row in live:
		var t := clampf(float(row.age) / float(row.ttl), 0.0, 1.0)
		var fade := (0.65 if subdued else 1.0) * (1.0 - smoothstep(0.25, 1.0, t))
		var ink := Color(Palette.PLAYER, fade)
		match row.kind:
			&"lightning":
				view.draw_polyline(row.points, Color(Palette.BG, fade), 9.0, true)
				view.draw_polyline(row.points, Color(Palette.GOLD, fade), 5.0, true)
				view.draw_polyline(row.points, Color(Palette.TEXT, fade), 2.0, true)
			&"shockwave", &"collapse":
				var r := float(row.width) * 0.5
				var inward: bool = row.kind == &"collapse"
				ink = Color(Palette.PLAYER_ACCENT if inward else Palette.GOLD, fade)
				view.draw_arc(row.pos, r, 0.0, TAU, 56, ink, 2.0, true)
				var fraction := 0.82 if subdued else lerpf(0.42, 1.0, 1.0 - t if inward else t)
				for i in 12:
					var angle := TAU * i / 12.0
					view.draw_arc(row.pos, r * fraction, angle, angle + 0.38, 8, ink, 4.0, true)
			&"compression", &"split_ray":
				_lane(view, row, fade, 0.0 if subdued else t)
		for point: Vector2 in row.hits:
			view.draw_arc(point, 14.0, 0.0, TAU, 5, ink, 2.0, true)


static func _lane(view: Node2D, row: Dictionary, fade: float, phase: float) -> void:
	var start := row.pos as Vector2
	var end := row.end as Vector2
	var side := (end - start).normalized().orthogonal()
	var radius := float(row.width) * 0.5
	var edge := side * radius
	view.draw_line(start, end, Color(Palette.BG, fade * 0.85), maxf(1.0, row.width), true)
	if row.kind == &"split_ray":
		view.draw_line(start + edge, end + edge, Color(Palette.PLAYER, fade), 2.0, true)
		view.draw_line(start - edge, end - edge, Color(Palette.PLAYER_ACCENT, fade), 2.0, true)
		view.draw_line(start, end, Color(Palette.GOLD, fade), 3.0, true)
	else:
		var rim := Color(Palette.PLAYER_ACCENT, fade)
		view.draw_line(start + edge, end + edge, rim, 3.0, true)
		view.draw_line(start - edge, end - edge, rim, 3.0, true)
		view.draw_line(start, end, Color(Palette.PLAYER, fade), 2.0, true)
		# Pinching magnetic collars are ornament; the parallel rails stay at
		# the actual authored half-width throughout the collapse.
		for i in 7:
			var centre := start.lerp(end, (i + 0.5) / 7.0)
			var extent := radius + (1.0 - phase) * (16.0 + 4.0 * cos(float(i)))
			view.draw_set_transform(centre, (end - start).angle(), Vector2(0.35, 1.0))
			view.draw_arc(Vector2.ZERO, extent, 0.0, TAU, 28, rim, 3.0, true)
		view.draw_set_transform(Vector2.ZERO)


static func construct(view: Node2D, row: Dictionary, subdued: bool) -> void:
	var at := row.get("pos", Vector2.ZERO) as Vector2
	var radius := maxf(1.0, float(row.get("radius", 6.0)))
	var alpha := 0.65 if subdued else 0.95
	var rim := Color(Palette.PLAYER_ACCENT, alpha)
	var light := Color(Palette.PLAYER, alpha)
	var gold := Color(Palette.GOLD, alpha)
	match row.kind:
		&"plane_telegraph":
			var end := row.end as Vector2
			var across := (end - at).normalized().orthogonal() * float(row.width) * 0.5
			view.draw_line(at - across, end + across, gold, 2.0, true)
			view.draw_line(at + across, end - across, gold, 2.0, true)
		&"anchor":
			if row.has("end"):
				view.draw_line(at, row.end, rim, 3.0, true)
			view.draw_arc(at, radius, 0.0, TAU, 5, rim, 3.0, true)
			view.draw_circle(at, 4.0, gold)
		&"prism":
			view.draw_arc(at, radius, 0.0, TAU, 4, light, 3.0, true)
			view.draw_arc(at, radius * 0.66, PI, PI + TAU, 4, gold, 2.0, true)
		&"orbital_construct":
			view.draw_arc(at, radius, 0.0, TAU, 7, light, 2.0, true)
			view.draw_arc(at, 6.0, 0.0, TAU, 5, gold, 3.0, true)
		&"well_spawn":
			view.draw_arc(at, radius, 0.0, TAU, 64, rim, 2.0, true)
			view.draw_circle(at, 12.0, Palette.BG)
			for i in 3:
				var angle := i * TAU / 3.0
				view.draw_arc(at, radius * 0.6, angle, angle + 1.35, 24, light, 2.0, true)
				view.draw_arc(at, 14.0, angle + 0.9, angle + 2.7, 14, gold, 3.0, true)
		_:
			view.draw_arc(at, radius, 0.0, TAU, 32, rim, 2.0, true)
