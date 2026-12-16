class_name RailWeaponOptions
extends RefCounted

var history := PackedVector3Array()
var head := 0
var angle := 0.0
var last := Vector3.ZERO
var formation := ""


func reset(at: Vector3) -> void:
	history.resize(OptionTrail.HISTORY)
	for i in history.size():
		history[i] = at - Vector3(0, 0, minf(1.5, i * 0.02))
	head = 0
	angle = 0.0
	last = at
	formation = ""


func step(r: RailWeapons, dt: float) -> void:
	var ship := r.mode.player_position
	if ship.distance_squared_to(last) > 0.000001:
		head = (head + 1) % history.size()
		history[head] = ship
	last = ship
	angle += dt * 3.2
	var bar := r.world.controller.receiver.bar
	var count := clampi(bar.level(&"option"), 0, r.OPTION_CAP)
	while r.options.live.size() > count:
		r.options.release(r.options.live.size() - 1)
	while r.options.live.size() < count:
		var p := r.options.acquire(&"option", ship)
		p.asset_key = "option"
		p.radius = 11.0 * r.UNITS
		p.size = Vector2.ONE * 22.0 * r.UNITS
		p.color = Palette.PLAYER_ACCENT
	formation = r.rules.s("option_formation")
	if formation.is_empty():
		formation = r.rules.s("option_mode")
		if r.world.controller.options.formation != "":
			formation = r.world.controller.options._active_formation()
	r.origins.clear()
	r.option_angles.clear()
	r.origins.append(ship)
	for i in count:
		var p := r.options.live[i]
		p.previous = p.position
		p.age += dt
		var at := history[posmod(head - (i + 1) * OptionTrail.SPACING, history.size())]
		var heading := (i - (count - 1) * 0.5) * r.world.controller.options.spread_angle_step
		match formation:
			"fixed":
				var tier := floori(i * 0.5) + 1
				var offset := (1.0 if i % 2 == 0 else -1.0) * tier
				at = ship + Vector3(0, offset * OptionTrail.FIXED_VERTICAL_STEP * r.UNITS, 0)
			"orbit":
				var a := angle + TAU * i / maxi(1, count)
				at = ship + Vector3(cos(a), sin(a), 0) * OptionTrail.ORBIT_RADIUS * r.UNITS
			"spread":
				at = ship + Vector3(sin(heading), 0, cos(heading)) * OptionTrail.SPREAD_RADIUS * r.UNITS
			"seek":
				var id := r.space.nearest(p.position, OptionTrail.SEEK_RADIUS * r.UNITS, r.space.empty)
				var speed := OptionTrail.SEEK_RETURN_SPEED
				if id >= 0:
					var target := r.space.position(id)
					at = target + (ship - target).normalized() * OptionTrail.SEEK_STANDOFF * r.UNITS
					at = ship + (at - ship).limit_length(OptionTrail.SEEK_LEASH * r.UNITS)
					speed = OptionTrail.SEEK_SPEED
				at = p.position.move_toward(at, speed * r.UNITS * dt)
		at.z = maxf(0.5, at.z)
		p.position = at
		r.origins.append(at)
		r.option_angles.append(heading if formation == "spread" else 0.0)
	if r.rules.b("options_block"):
		_block_shots(r)


func _block_shots(r: RailWeapons) -> void:
	var rail := r.mode.rail_space
	for slot in range(rail.count - 1, -1, -1):
		var id: int = rail.ids[slot]
		var key := String(r.mode.flight.sprites.get(id, ""))
		if not key.begins_with("shot_"):
			continue
		for p in r.options.live:
			if RailCollision.spheres_overlap(p.position, OptionTrail.BLOCK_RADIUS * r.UNITS,
					rail.positions[slot], rail.radii[slot]):
				RailWeaponFire.burst(r, rail.positions[slot], &"armor_spark", p.color, 0.25)
				r.mode._despawn_entity(id)
				break
