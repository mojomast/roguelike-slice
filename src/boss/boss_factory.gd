class_name BossFactory
extends RefCounted
## Composes a boss Entity: hull sprite, core sprite, an armored hull
## hitbox per circle, a weak-point core hitbox, Health, Mover, one Emitter
## per gun and a BossBrain. The hull holds one art pose per phase.


static func build(def: BossDef) -> Entity:
	var e := Entity.new()
	e.name = "Boss_%s" % def.id
	e.entity_id = def.id
	e.team = Entity.Team.ENEMY
	e.points = def.points
	e.def = def
	e.position = def.enter_from
	var k := def.body_scale
	var hull := BossSprite.new()
	hull.name = "Hull"
	hull.asset_key = def.sprite_key
	hull.size = def.size
	hull.scale = Vector2.ONE * k
	hull.flip_h = true
	e.add_child(hull)
	var core := BossSprite.new()
	core.name = "Core"
	core.asset_key = def.core_sprite_key
	core.size = Vector2.ONE * def.core_radius * 2.2
	core.scale = Vector2.ONE * k
	core.position = def.scaled_core_offset()
	e.add_child(core)
	var light := PointLight2D.new()
	light.texture = VfxTextures.get_texture("soft")
	light.texture_scale = 5.0 * k
	light.color = Palette.CORE
	light.energy = 1.2
	light.position = def.scaled_core_offset()
	e.add_child(light)
	var health := Health.new()
	health.name = "Health"
	health.max_hp = def.hp
	e.add_child(health)
	var mover := Mover.new()
	mover.name = "Mover"
	e.add_child(mover)
	var core_box := Hitbox.new()
	core_box.name = "CoreHitbox"
	core_box.radius = def.scaled_core_radius()
	core_box.position = def.scaled_core_offset()
	core_box.damage_mult = def.core_damage_mult
	core_box.armored = _has_exposing_part(def)
	e.add_child(core_box)
	for i in def.hull_circles.size():
		var c := def.scaled_hull_circle(i)
		var hb := Hitbox.new()
		hb.name = "Hull%d" % i
		hb.radius = c.z
		hb.position = Vector2(c.x, c.y)
		hb.armored = true
		e.add_child(hb)
	for i in def.gun_offsets.size():
		var em := Emitter.new()
		em.name = "Gun%d" % i
		em.position = def.scaled_gun_offset(i)
		em.telegraph_vfx = &"telegraph"
		em.muzzle_guard_radius = def.muzzle_safe_radius
		e.add_child(em)
		em.telegraphed.connect(core.flash.bind(0.15))
	var made: Array[BossPart] = []
	for part_def in def.parts:
		var part_box := BossPart.PartHitbox.new()
		part_box.name = "PartHitbox_%s" % part_def.id
		part_box.radius = part_def.hitbox_radius * k
		part_box.position = part_def.offset * k
		part_box.armored = part_def.armored
		e.add_child(part_box)
		var part := BossPart.new()
		part.name = "Part_%s" % part_def.id
		part.setup(part_def, part_box, k, def.muzzle_safe_radius)
		e.add_child(part)
		made.append(part)
	if not made.is_empty():
		var bars := BossPartBars.new()
		bars.name = "PartBars"
		bars.setup(made, k)
		e.add_child(bars)
	var brain := BossBrain.new()
	brain.name = "Brain"
	brain.def = def
	e.add_child(brain)
	brain.phase_changed.connect(func(i: int) -> void: hull.pose = i)
	return e


static func _has_exposing_part(def: BossDef) -> bool:
	for part in def.parts:
		if part.exposes_core:
			return true
	return false
