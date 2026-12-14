extends GutTest
## LIVE-BOSSES: body_scale is the one data knob behind 2-3x bosses. The factory
## must place hull, core, guns and parts from the same scaled geometry, keep the
## art crisp, and leave a 1x def exactly as authored.

const DT := 1.0 / 60.0

var combat: CombatSpace


func before_each() -> void:
	combat = CombatSpace.new()


func after_each() -> void:
	combat.dispose()


func _defs() -> Array[BossDef]:
	var out: Array[BossDef] = []
	for res: Resource in ResourceDirectory.load_all("res://data/bosses"):
		if res is BossDef:
			out.append(res as BossDef)
	return out


func test_every_shipped_boss_is_two_to_three_times_larger() -> void:
	var defs := _defs()
	assert_eq(defs.size(), 16, "all sixteen bosses and mid-bosses are covered")
	for def in defs:
		assert_gte(def.body_scale, 2.0, "%s is at least 2x" % def.id)
		assert_lte(def.body_scale, 3.0, "%s is at most 3x" % def.id)


func test_factory_scales_every_hitbox_gun_and_part_from_the_def() -> void:
	for def in _defs():
		var k := def.body_scale
		var b := BossFactory.build(def)
		add_child_autofree(b)
		var core := b.get_node("CoreHitbox") as Hitbox
		assert_almost_eq(core.radius, def.core_radius * k, 0.001, "%s core radius" % def.id)
		assert_true(core.position.is_equal_approx(def.core_offset * k), "%s core offset" % def.id)
		for i in def.hull_circles.size():
			var hb := b.get_node("Hull%d" % i) as Hitbox
			var c := def.hull_circles[i]
			assert_almost_eq(hb.radius, c.z * k, 0.001, "%s hull %d radius" % [def.id, i])
			assert_true(hb.position.is_equal_approx(Vector2(c.x, c.y) * k), "%s hull %d offset" % [def.id, i])
		for i in def.gun_offsets.size():
			var gun := b.get_node("Gun%d" % i) as Emitter
			assert_true(gun.position.is_equal_approx(def.gun_offsets[i] * k), "%s gun %d" % [def.id, i])
		for part_def in def.parts:
			var box := b.get_node("PartHitbox_%s" % part_def.id) as Hitbox
			assert_almost_eq(box.radius, part_def.hitbox_radius * k, 0.001, "%s %s radius" % [def.id, part_def.id])
			var part := b.get_node("Part_%s" % part_def.id) as BossPart
			assert_true(part.position.is_equal_approx(part_def.offset * k), "%s %s position" % [def.id, part_def.id])
			assert_true(part.position.is_equal_approx(box.position), "%s %s art sits on its hitbox" % [def.id, part_def.id])
			assert_true((part.get_node("Art") as Node2D).scale.is_equal_approx(Vector2.ONE * k), "%s %s art scale" % [def.id, part_def.id])
		assert_true((b.get_node("Hull") as Node2D).scale.is_equal_approx(Vector2.ONE * k), "%s hull art scale" % def.id)


func test_boss_art_stays_nearest_filtered_after_a_reskin() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var b := BossFactory.build(def)
	add_child_autofree(b)
	for path in ["Hull", "Core"]:
		var sprite := b.get_node(path) as SkinnedSprite
		assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "%s starts nearest" % path)
		sprite.refresh()
		assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "%s survives refresh" % path)
	var part := b.get_node("Part_gate_top/Art") as SkinnedSprite
	assert_eq(part.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "part art is nearest")


func test_a_default_def_is_built_at_authored_size() -> void:
	var def := BossDef.new()
	def.id = &"unscaled"
	def.hull_circles = [Vector3(10, 20, 30)] as Array[Vector3]
	assert_eq(def.body_scale, 1.0)
	assert_eq(def.scaled_size(), def.size)
	var b := BossFactory.build(def)
	add_child_autofree(b)
	var hb := b.get_node("Hull0") as Hitbox
	assert_eq(hb.radius, 30.0)
	assert_eq(hb.position, Vector2(10, 20))


func test_part_health_bar_shows_only_for_damaged_live_parts() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var b := BossFactory.build(def)
	add_child_autofree(b)
	var part := b.get_node("Part_gate_top") as BossPart
	assert_eq(BossPartBars.fill_for(part), -1.0, "no bar at full health")
	part.health().hp = part.health().max_hp * 0.5
	assert_almost_eq(BossPartBars.fill_for(part), 0.5, 0.001, "half health draws half a bar")
	part.dead = true
	assert_eq(BossPartBars.fill_for(part), -1.0, "no bar once destroyed")
	assert_not_null(b.get_node_or_null("PartBars"), "a boss with parts mounts the bars view")
