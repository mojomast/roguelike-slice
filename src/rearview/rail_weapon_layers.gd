class_name RailWeaponLayers
extends RefCounted
## WeaveVolley is the sole composition planner. This adapts its armed shot
## to a 3D trajectory and delegates data-driven elements/triggers to RailWeaponLayerFx.
var planner := LayerSim.new()
var template := WeaveShot.new()
var fx := RailWeaponLayerFx.new()
var budget := 0
var procs := 0
var reaction_ids: Array[StringName] = []


func _init() -> void:
	# We only use the pure arm operation, not LayerSimFx's 2D execution path.
	planner.fx.sim = null


func clear() -> void:
	planner.reset()
	fx.clear()
	budget = 0
	procs = 0
	reaction_ids.clear()


func begin_tick(r: RailWeapons, dt: float) -> void:
	budget = LayerBalance.MAX_PROCS_PER_TICK
	fx.tick(r, self, dt)


func volley(r: RailWeapons, weapon: WeaponDef, origin: Vector3,
		resolved: Dictionary = {}) -> void:
	var scale := LayerBalance.live_scale()
	if scale <= 0.0 or r.weave_gap > 0.0 or r.weave.is_empty():
		return
	var plan := resolved
	if plan.is_empty():
		var presenter := r._composition as WeavePresenter
		if r.world != null and r.world.controller != null:
			presenter = r.world.controller.weapons.weave_view
		plan = presenter.resolved_plan(r.weave)
	planner._stack = r.weave
	var count := int(plan.count)
	var forward := r.space.direction(origin)
	var lateral := RailWeaponSpace.side(forward)
	var look := r.style.weapon_look(r, weapon.id)
	var spawned := false
	for i in count:
		var p := r.woven.acquire(&"weave", origin)
		if p.is_empty():
			break
		spawned = true
		WeaveVolley.arm(planner, template, Vector2.ZERO, plan, i, count,
			weapon.damage * scale * r.rules.f("damage_mult") * float(plan.get("damage_scale", 1.0)), 0)
		p.velocity = RailWeaponSpace.lift(template.vel, forward, lateral) * r.UNITS
		p.direction = forward
		p.side = lateral
		p.up = forward.cross(lateral).normalized()
		p.weapon_id = weapon.id
		p.stack = r.weave
		p.composition = plan
		p.asset_key = "bullet_player"
		p.look = look
		p.color = look.head
		p.size = Vector2(18, 8) * r.UNITS
		p.speed = template.speed * r.UNITS
		p.radius = template.radius * r.UNITS
		p.life = template.life
		p.damage = template.damage
		p.pierce = template.pierce
		p.bounces = template.bounces
		p.homing = template.homing
		p.split = template.split
		p.chain = template.chain
		p.helix = template.helix * r.UNITS
		p.returning = template.returning
		p.phase_skip = template.phase
		p.mine = template.mine
		p.orbit = template.orbit
		p.orbit_arm = template.orbit_arm * r.UNITS
		p.phase = template.orbit_angle
		p.elements.append_array(template.elements)
		p.triggers.append_array(template.triggers)
		p.element_scale = WeaponRack.ELEMENT_BOOST if r.swap_volleys > 0 else 1.0
	if spawned:
		r.weave_gap = LayerBalance.VOLLEY_GAP
		r.swap_volleys = maxi(0, r.swap_volleys - 1)


func move_shot(r: RailWeapons, p: Dictionary, dt: float) -> bool:
	var speed := float(p.speed)
	if float(p.orbit) != 0.0:
		p.phase += float(p.orbit) * dt
		p.travel += speed * 0.35 * dt
		p.position = p.origin + p.direction * float(p.travel) + \
			(p.side * cos(float(p.phase)) + p.up * sin(float(p.phase))) * float(p.orbit_arm)
	else:
		if float(p.homing) > 0.0:
			var id := r.space.nearest(p.position, 280.0 * r.UNITS, p.hit)
			if id >= 0:
				var desired: Vector3 = (r.space.position(id) - p.position).normalized() * speed
				p.velocity = p.velocity.lerp(desired, clampf(float(p.homing) * dt, 0.0, 1.0))
		if bool(p.returning) and float(p.age) > float(p.life) * 0.4:
			var back: Vector3 = p.origin - p.position
			if back.length() <= 6.0 * r.UNITS:
				return false
			p.velocity = back.normalized() * speed
		p.travel += p.velocity.length() * dt
		p.position += p.velocity * dt
		if float(p.helix) > 0.0:
			p.position += p.side * sin(float(p.travel) / r.UNITS * 0.05) * float(p.helix) * dt
	return true


func impact(r: RailWeapons, p: Dictionary, id: int, at: Vector3) -> void:
	if budget <= 0:
		return
	var amount := float(p.damage)
	if fx.marked.has(id):
		amount *= 1.0 + float(fx.marked[id])
		fx.marked.erase(id)
	if not hurt(r, id, amount, at):
		return
	fx.elements(r, self, p, id, amount, at)
	if int(p.chain) > 0:
		fx.chain(r, self, at, id, amount * 0.7, int(p.chain), p.color, p.look)
	if int(p.split) > 0 and int(p.depth) < LayerBalance.MAX_RECURSION:
		for turn in [-0.55, 0.55]:
			child(r, p, at, p.velocity.rotated(p.up, turn), amount * 0.5,
				int(p.depth) + 1, int(p.split) - 1)
	var composition: Dictionary = p.get("composition", {})
	for trigger_id: StringName in p.triggers:
		var definition := LayerLibrary.layer(trigger_id)
		if definition != null:
			fx.trigger(r, self, definition, p.stack, at, amount, int(p.depth), p.look,
				composition)
	RailWeaponFire.burst(r, at, &"hit_spark", p.color, 0.18, &"burst", p.look)


func hurt(r: RailWeapons, id: int, amount: float, at: Vector3) -> bool:
	if budget <= 0 or amount <= 0.0:
		return false
	budget -= 1
	var accepted := r.hurt(id, amount, at)
	if accepted:
		procs += 1
	return accepted


func explode(r: RailWeapons, at: Vector3, radius: float, amount: float, color: Color,
		look: Dictionary = {}) -> void:
	for id in r.space.ids:
		if r.space.damageable(id) and r.space.overlaps(id, at, radius):
			hurt(r, id, amount, at)
	RailWeaponFire.burst(r, at, &"explode_small", color, radius, &"burst", look)


func child(r: RailWeapons, parent: Dictionary, at: Vector3, velocity: Vector3,
		amount: float, depth: int, split: int = 0, look: Dictionary = {}) -> void:
	if depth > LayerBalance.MAX_RECURSION:
		return
	var p := r.woven.acquire(&"weave", at)
	if p.is_empty():
		return
	p.velocity = velocity
	p.direction = velocity.normalized()
	p.side = RailWeaponSpace.side(p.direction)
	p.up = p.direction.cross(p.side).normalized()
	p.speed = velocity.length()
	p.damage = amount
	p.depth = depth
	p.radius = LayerSim.SHOT_RADIUS * r.UNITS
	p.life = 0.45
	p.color = Color.WHITE
	p.look = look
	if not look.is_empty():
		p.color = look.head
		p.weapon_id = look.gun
	p.asset_key = "bullet_player"
	p.split = split
	if not parent.is_empty():
		p.stack = parent.stack
		p.composition = parent.get("composition", {})
		p.elements.append_array(parent.elements)
		p.triggers.append_array(parent.triggers)
		p.homing = parent.homing
		p.life = float(parent.life) * 0.6
		p.radius = parent.radius
		p.color = parent.color
		p.look = parent.look
		p.weapon_id = parent.weapon_id
		p.hit.merge(parent.hit)


func note_kill(r: RailWeapons, at: Vector3) -> void:
	if LayerBalance.live_scale() <= 0.0 or budget <= 0:
		return
	for id in r.weave.ids_of(LayerDef.Kind.TRIGGER):
		var definition := LayerLibrary.layer(id)
		if definition.on_kill:
			fx.trigger(r, self, definition, r.weave, at, 4.0 * LayerBalance.live_scale(), 1,
				r.style.weapon_look(r, r.main.id))
