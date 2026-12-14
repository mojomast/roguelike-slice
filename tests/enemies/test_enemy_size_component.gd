extends GutTest
## LIVE-ENEMIES: EnemySize growth, pulse, hitbox, tempo, anger and eating.

const HORNET := preload("res://data/enemies/hornet.tres")
const DT := 1.0 / 60.0

var table: EnemySizeTable
var ctx: WorldContext


func before_each() -> void:
	table = EnemySizeTable.default()
	ctx = WorldContext.new()


func _build(tier_id: StringName, scale: float, at: Vector2 = Vector2(700, 360), def: EnemyDef = HORNET) -> Entity:
	var t := table.tier(tier_id)
	var e := EnemyFactory.build(def, at, false, tier_id == &"elite", EnemySizePick.new(t, scale, at.y))
	add_child_autofree(e)
	var mover := e.get_component(Mover) as Mover
	if mover != null:
		mover.held = true
	ctx.enemies.append(e)
	return e


func _run(e: Entity, seconds: float) -> void:
	for i in int(seconds * 60.0):
		e.tick(DT, ctx)


func test_factory_without_a_pick_is_unchanged() -> void:
	var e := EnemyFactory.build(HORNET, Vector2(700, 360))
	add_child_autofree(e)
	assert_null(e.get_component(EnemySize))
	assert_eq(e.tempo, 1.0)
	assert_eq(e.points, HORNET.points)


func test_brute_stats_come_from_the_tier() -> void:
	var t := table.tier(&"brute")
	var e := _build(&"brute", 1.5)
	assert_almost_eq(e.health().max_hp, HORNET.hp * t.hp_mult, 0.001)
	assert_eq(e.points, int(round(float(HORNET.points) * t.points_mult)))
	assert_almost_eq(e.tempo, t.tempo_mult, 0.0001)
	assert_not_null(e.get_component(EnemyHpBar))


func test_elite_tier_keeps_elite_hp_and_points() -> void:
	var e := _build(&"elite", 1.6)
	assert_almost_eq(e.health().max_hp, HORNET.hp * EnemyFactory.ELITE_HP_MULT, 0.001)
	assert_eq(e.points, int(round(float(HORNET.points) * EnemyFactory.ELITE_POINTS_MULT)))
	assert_true(EnemyFactory.is_elite(e))


func test_growth_tween_starts_small_and_ends_at_full_scale() -> void:
	var t := table.tier(&"giant")
	var e := _build(&"giant", 2.2)
	var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
	var start := sprite.scale.x
	assert_almost_eq(start, 2.2 * t.spawn_scale, 0.05)
	_run(e, t.grow_time * 0.5)
	assert_gt(sprite.scale.x, start, "growing")
	_run(e, t.grow_time)
	var comp := e.get_component(EnemySize) as EnemySize
	assert_true(comp.is_grown())
	assert_almost_eq(comp.body_scale, 2.2, 0.001)
	assert_almost_eq(sprite.scale.x, 2.2, 2.2 * t.pulse_amp * 1.01 + 0.001)


func test_pulse_stays_within_its_band_for_life() -> void:
	var t := table.tier(&"brute")
	var e := _build(&"brute", 1.4)
	var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
	_run(e, t.grow_time + 0.1)
	var lo := 99.0
	var hi := 0.0
	for i in 600:
		e.tick(DT, ctx)
		lo = minf(lo, sprite.scale.x)
		hi = maxf(hi, sprite.scale.x)
	assert_gt(hi - lo, 0.01, "it breathes")
	assert_lte(hi, 1.4 * (1.0 + t.pulse_amp) + 0.001)
	assert_gte(lo, 1.4 * (1.0 - t.pulse_amp) - 0.001)


func test_hitbox_follows_body_scale_but_not_the_pulse() -> void:
	var t := table.tier(&"giant")
	var e := _build(&"giant", 2.4)
	var hb := e.get_component(Hitbox) as Hitbox
	# Entity.tick scales dt by tempo, so wall time has to cover the tween.
	_run(e, t.grow_time / maxf(t.tempo_mult, 0.05) + 0.4)
	var settled := hb.radius
	var expect := minf(HORNET.hitbox_radius * (1.0 + 1.4 * t.hitbox_fit), t.max_hitbox_radius)
	assert_almost_eq(settled, expect, 0.3)
	for i in 120:
		e.tick(DT, ctx)
		assert_eq(hb.radius, settled, "pulse never jitters the hitbox")
	assert_lte(settled, t.max_hitbox_radius)


func test_tempo_slows_a_giant_and_scales_movement() -> void:
	var plain := EnemyFactory.build(HORNET, Vector2(900, 360))
	add_child_autofree(plain)
	var giant := _build(&"giant", 2.2, Vector2(900, 360))
	for i in 120:
		plain.tick(DT, ctx)
		giant.tick(DT, ctx)
	var plain_dx := 900.0 - plain.position.x
	var giant_dx := 900.0 - giant.position.x
	assert_gt(plain_dx, 0.0)
	assert_lt(giant_dx, plain_dx * 0.85, "the giant covers less ground")


func test_anger_triggers_once_below_the_threshold() -> void:
	var t := table.tier(&"brute")
	var e := _build(&"brute", 1.4)
	var comp := e.get_component(EnemySize) as EnemySize
	watch_signals(comp)
	_run(e, 0.6)
	assert_false(comp.angry)
	var before := e.tempo
	e.health().hp = e.health().max_hp * (t.anger_hp_fraction - 0.05)
	e.tick(DT, ctx)
	assert_true(comp.angry)
	assert_gt(e.tempo, before)
	assert_signal_emit_count(comp, "anger_started", 1)
	_run(e, 1.0)
	assert_signal_emit_count(comp, "anger_started", 1)


func test_a_brute_eats_a_smaller_ally_and_gains_a_buff() -> void:
	var t := table.tier(&"brute")
	var brute := _build(&"brute", 1.4, Vector2(600, 300))
	var prey := EnemyFactory.build(HORNET, Vector2(610, 305))
	add_child_autofree(prey)
	prey.serial = 5
	ctx.enemies.append(prey)
	var comp := brute.get_component(EnemySize) as EnemySize
	brute.health().hp = brute.health().max_hp * 0.5
	var hp_before := brute.health().hp
	_run(brute, t.grow_time / maxf(t.tempo_mult, 0.05) + 1.0)
	assert_eq(comp.meals, 1)
	assert_true(prey.dead, "the ally is gone")
	assert_false(ctx.enemies.has(prey))
	assert_gt(brute.health().hp, hp_before, "it healed")
	assert_gt(comp.buff_left, 0.0)
	assert_gt(comp.body_scale, 1.4, "and grew")


func test_eating_respects_caps_tier_and_reach() -> void:
	var t := table.tier(&"brute")
	var brute := _build(&"brute", 1.4, Vector2(600, 300))
	var far := EnemyFactory.build(HORNET, Vector2(900, 300))
	add_child_autofree(far)
	ctx.enemies.append(far)
	var peer := _build(&"brute", 1.4, Vector2(610, 300))
	_run(brute, t.grow_time / maxf(t.tempo_mult, 0.05) + 1.0)
	assert_false(far.dead, "out of reach")
	assert_false(peer.dead, "same tier is never prey")
	var comp := brute.get_component(EnemySize) as EnemySize
	assert_eq(comp.meals, 0)
	for i in 3:
		var p := EnemyFactory.build(HORNET, Vector2(605, 300))
		add_child_autofree(p)
		ctx.enemies.append(p)
	_run(brute, 12.0)
	assert_eq(comp.meals, t.eat_max, "capped at eat_max")


func test_devour_picks_the_nearest_prey_then_lowest_serial() -> void:
	var t := table.tier(&"giant")
	var giant := _build(&"giant", 2.2, Vector2(600, 300))
	giant.serial = 1
	var a := EnemyFactory.build(HORNET, Vector2(640, 300))
	var b := EnemyFactory.build(HORNET, Vector2(620, 300))
	for p in [a, b]:
		add_child_autofree(p)
		ctx.enemies.append(p)
	a.serial = 2
	b.serial = 3
	var r := (giant.get_component(EnemySize) as EnemySize).radius()
	assert_eq(EnemyDevour.find_prey(giant, t, r, ctx.enemies, ctx.bounds), b, "nearest wins")
	b.position = Vector2(640, 300)
	assert_eq(EnemyDevour.find_prey(giant, t, r, ctx.enemies, ctx.bounds), a, "tie goes to the lower serial")


func test_anger_eases_scale_tint_and_tempo_instead_of_jumping() -> void:
	var t := table.tier(&"brute")
	var e := _build(&"brute", 1.4)
	var comp := e.get_component(EnemySize) as EnemySize
	var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
	_run(e, t.grow_time + 0.3)
	var tint_before := sprite.tint
	var tempo_before := e.tempo
	var scale_before := comp.body_scale
	e.health().hp = e.health().max_hp * 0.1
	e.tick(DT, ctx)
	assert_true(comp.angry)
	assert_gt(comp.anger_mix, 0.0)
	assert_lt(comp.anger_mix, 0.2, "one tick is a small step")
	assert_lt(e.tempo, tempo_before * t.anger_tempo_mult, "tempo has not jumped")
	assert_lt(comp.body_scale, scale_before * (1.0 + t.anger_scale_bump), "scale has not jumped")
	_run(e, t.anger_tween * 0.5)
	assert_between(comp.anger_mix, 0.3, 0.7, "half way mid-tween")
	_run(e, t.anger_tween)
	assert_almost_eq(comp.anger_mix, 1.0, 0.001)
	assert_almost_eq(e.tempo, tempo_before * t.anger_tempo_mult, 0.001)
	assert_ne(sprite.tint, tint_before, "the tint reddened")
	assert_gt(sprite.tint.r, sprite.tint.b)


func test_a_meal_grows_the_eater_over_its_tween() -> void:
	var t := table.tier(&"giant")
	var giant := _build(&"giant", 2.0, Vector2(600, 300))
	var comp := giant.get_component(EnemySize) as EnemySize
	_run(giant, t.grow_time + 0.1)
	var before := comp.body_scale
	var prey := EnemyFactory.build(HORNET, Vector2(615, 300))
	add_child_autofree(prey)
	ctx.enemies.append(prey)
	var jumped := false
	var last := before
	var reached := false
	for i in 120:
		giant.tick(DT, ctx)
		if comp.meals > 0:
			if comp.body_scale - last > before * t.eat_growth * 0.5:
				jumped = true
			if comp.body_scale > before * 1.02:
				reached = true
		last = comp.body_scale
	assert_eq(comp.meals, 1)
	assert_false(jumped, "growth is spread over several ticks")
	assert_true(reached, "and it does arrive")


func test_nearest_filter_survives_skin_refresh_on_generated_enemies() -> void:
	var e := _build(&"brute", 1.4)
	var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
	assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
	sprite.refresh()
	EventBus.skin_changed.emit("x", "x")
	assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "a refresh keeps it pinned")


func test_nearest_filter_survives_skin_refresh_on_scene_enemies() -> void:
	var walker := load("res://data/enemies/walker.tres") as EnemyDef
	var e := _build(&"brute", 1.4, Vector2(700, 360), walker)
	var sprites := e.find_children("*", "SkinnedSprite", true, false)
	assert_gt(sprites.size(), 0)
	for node in sprites:
		var sprite := node as SkinnedSprite
		sprite.refresh()
		assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)


func test_unsized_sprites_keep_the_skin_filter() -> void:
	var e := EnemyFactory.build(HORNET, Vector2(700, 360))
	add_child_autofree(e)
	assert_eq((e.get_component(SkinnedSprite) as SkinnedSprite).filter_override, -1)


func test_hit_flash_is_heavier_than_a_normal_enemy() -> void:
	for id in [&"brute", &"elite", &"giant"]:
		var t := table.tier(id)
		assert_gt(t.flash_strength, 1.0, "%s flash multiplier is above 1" % id)
		assert_gte(t.flash_floor, 0.85, "%s never flashes faintly" % id)
		assert_gt(t.flash_time, 0.08, "%s holds the flash longer than the 0.08 s default" % id)
