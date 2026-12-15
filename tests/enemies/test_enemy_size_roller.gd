extends GutTest
## LIVE-ENEMIES: seeded size rolls and the lane limits.

const HORNET := preload("res://data/enemies/hornet.tres")
const SWARMLING := preload("res://data/enemies/swarmling.tres")

var roller: EnemySizeRoller
var ctx: WorldContext
var spawned: Array[Entity] = []


func before_each() -> void:
	roller = EnemySizeRoller.new()
	roller.begin(SeededRng.new(11))
	ctx = WorldContext.new()
	ctx.time = 60.0
	spawned.clear()


func after_each() -> void:
	for e in spawned:
		if is_instance_valid(e):
			e.free()
	spawned.clear()


func _spawn(pick: EnemySizePick, at: Vector2 = Vector2(1300, 300)) -> Entity:
	var e := EnemyFactory.build(HORNET, at, false, pick.tier.id == &"elite", pick)
	add_child(e)
	spawned.append(e)
	ctx.enemies.append(e)
	return e


func test_no_rolls_before_the_warmup() -> void:
	ctx.time = 6.0
	for i in 200:
		assert_null(roller.pick(HORNET, Vector2(1300, 360), false, ctx), "plain opening")


func test_rank_zero_rolls_brutes_and_giants_after_warmup() -> void:
	var seen := {}
	for i in 600:
		ctx.time = 12.0 + float(i) * 3.0
		var p := roller.pick(HORNET, Vector2(1300, 200.0 + float(i % 7) * 50.0), false, ctx)
		if p != null:
			seen[p.tier.id] = true
	assert_true(seen.has(&"brute"), "brutes appear on rank 0")
	assert_true(seen.has(&"giant"), "a giant appears on rank 0")


func test_same_seed_same_picks() -> void:
	var a := _sequence(5)
	var b := _sequence(5)
	assert_eq(a, b)
	assert_ne(_sequence(6), a, "a different seed differs")


func _sequence(seed_value: int) -> Array:
	var r := EnemySizeRoller.new()
	r.begin(SeededRng.new(seed_value))
	var c := WorldContext.new()
	var out: Array = []
	for i in 300:
		c.time = 12.0 + float(i) * 2.5
		var p := r.pick(HORNET, Vector2(1300, 120.0 + float(i % 9) * 55.0), i % 40 == 0, c)
		out.append("%s:%.3f:%.1f" % [p.tier.id, p.scale, p.y] if p != null else "-")
	return out


func test_each_call_draws_the_same_amount_whatever_the_outcome() -> void:
	var a := EnemySizeRoller.new()
	a.begin(SeededRng.new(3))
	var b := EnemySizeRoller.new()
	b.begin(SeededRng.new(3))
	var early := WorldContext.new()
	early.time = 1.0
	var late := WorldContext.new()
	late.time = 100.0
	for i in 5:
		a.pick(HORNET, Vector2(1300, 360), false, early)
		b.pick(SWARMLING, Vector2(1300, 360), false, late)
	var pa := a.pick(HORNET, Vector2(1300, 360), false, late)
	var pb := b.pick(HORNET, Vector2(1300, 360), false, late)
	assert_eq(pa == null, pb == null, "draw count does not depend on eligibility")
	if pa != null and pb != null:
		assert_almost_eq(pa.scale, pb.scale, 0.0001)


func test_ineligible_defs_never_roll() -> void:
	for i in 400:
		ctx.time = 12.0 + float(i) * 3.0
		assert_null(roller.pick(SWARMLING, Vector2(1300, 360), false, ctx))


func test_a_brute_is_guaranteed_by_force_after() -> void:
	var brute := EnemySizeTable.default().tier(&"brute")
	ctx.time = brute.force_after + 1.0
	var got := false
	for i in 40:
		if roller.pick(HORNET, Vector2(1300, 360), false, ctx) != null:
			got = true
			break
	assert_true(got, "after force_after the next eligible spawn is sized")
	assert_gte(roller.spawned_count(&"brute") + roller.spawned_count(&"giant"), 1)


func test_elites_always_get_the_elite_tier_and_a_clamped_y() -> void:
	var p := roller.pick(HORNET, Vector2(1300, -50), true, ctx)
	assert_not_null(p)
	assert_eq(p.tier.id, &"elite")
	assert_gt(p.y, ctx.bounds.position.y, "kept inside the arena")
	assert_gte(p.scale, 1.5)
	assert_lte(p.scale, 1.8)


func test_picks_stay_inside_the_arena() -> void:
	for i in 200:
		ctx.time = 12.0 + float(i) * 3.0
		var y := -100.0 if i % 2 == 0 else 900.0
		var p := roller.pick(HORNET, Vector2(1300, y), false, ctx)
		if p == null:
			continue
		var r := roller.table.radius_for(HORNET, p.tier, p.scale)
		assert_gte(p.y - r, ctx.bounds.position.y)
		assert_lte(p.y + r, ctx.bounds.end.y)


func test_giants_are_limited_to_one_alive() -> void:
	var giant := EnemySizeTable.default().tier(&"giant")
	var first := EnemySizePick.new(giant, 2.2, 150.0)
	_spawn(first, Vector2(900, 150))
	var giants := 0
	for i in 300:
		ctx.time = 60.0 + float(i) * 30.0
		var p := roller.pick(HORNET, Vector2(1300, 600), false, ctx)
		if p != null and p.tier.id == &"giant":
			giants += 1
	assert_eq(giants, 0, "a live giant blocks another")


func test_lane_clearance_downgrades_a_pick_that_would_wall_off_a_lane() -> void:
	var brute := EnemySizeTable.default().tier(&"brute")
	var mid := EnemySizePick.new(brute, 1.5, 360.0)
	_spawn(mid, Vector2(1000, 360))
	for i in 200:
		ctx.time = 60.0 + float(i) * 10.0
		var p := roller.pick(HORNET, Vector2(1300, 380), false, ctx)
		assert_null(p, "a same-lane spawn beside a live big is never sized")


func test_big_enemies_alive_are_capped() -> void:
	var table := EnemySizeTable.default()
	var brute := table.tier(&"brute")
	var ys := [90.0, 360.0, 630.0]
	for i in ys.size():
		_spawn(EnemySizePick.new(brute, 1.3, ys[i]), Vector2(1000, ys[i]))
	assert_eq(ctx.enemies.size(), table.max_big_alive)
	for i in 200:
		ctx.time = 60.0 + float(i) * 10.0
		assert_null(roller.pick(HORNET, Vector2(1300, 200), false, ctx))


func test_min_gap_between_the_same_tier() -> void:
	var brute := EnemySizeTable.default().tier(&"brute")
	ctx.time = brute.force_after + 1.0
	var first: EnemySizePick = null
	for i in 40:
		first = roller.pick(HORNET, Vector2(1300, 360), false, ctx)
		if first != null:
			break
	assert_not_null(first)
	var tier := first.tier
	ctx.time += tier.min_gap * 0.4
	for i in 100:
		var p := roller.pick(HORNET, Vector2(1300, 360), false, ctx)
		if p != null:
			assert_ne(p.tier.id, tier.id, "same tier waits out its gap")
