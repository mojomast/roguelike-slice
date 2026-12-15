extends GutTest

const ENEMY := BulletField.Team.ENEMY
const ORIGIN := Vector2(840, 360)
const TARGET := Vector2(200, 360)

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func test_shipped_corridors_clear_a_player_at_180px_across_rank_and_sweep() -> void:
	var patterns: Array[PatternDef] = [
		preload("res://data/enemies/turret.tres").patterns[0],
		preload("res://data/enemies/fibrin_weaver.tres").patterns[0],
		preload("res://data/enemies/paint_can.tres").patterns[0],
		preload("res://data/bosses/clot_colossus.tres").phases[0].patterns[0],
		preload("res://data/bosses/windup_giant.tres").phases[0].patterns[0],
		preload("res://data/bosses/ink_tyrant.tres").phases[0].patterns[0],
		preload("res://data/bosses/hive_guardian.tres").phases[0].patterns[0],
		preload("res://data/bosses/forge_core.tres").phases[0].patterns[0],
	]
	var pool := field.pools[ENEMY]
	for p in patterns:
		var clearance := INF
		var travel := 0.0
		var tightest_spacing := INF
		for rank: float in [0.0, 1.0, 2.0]:
			for volley in 24:
				field.cancel_all(ENEMY)
				PatternRunner.fire(p, field, ENEMY, ORIGIN, TARGET, p.spin_deg * volley, rank)
				var split := floori(pool.count * 0.5)
				var axis := (pool.vel[split - 1].normalized() + pool.vel[split].normalized()).normalized()
				travel = maxf(travel, absf(axis.y * 180.0))
				var probe := axis * 180.0
				for i in pool.count:
					var dir := pool.vel[i].normalized()
					var radius := field.get_def(pool.def_index[i]).radius
					clearance = minf(clearance, absf(probe.cross(dir)) - radius)
					if i > 0:
						tightest_spacing = minf(tightest_spacing, pool.vel[i - 1].angle_to(dir))
		assert_gt(clearance, 24.0, "%s: both bullet rims leave space to steer" % p.id)
		assert_gt(travel, 12.0, "%s: opening moves" % p.id)
		assert_gt(tightest_spacing, deg_to_rad(3.0), "%s: no collapsed banks" % p.id)


func test_forge_twin_guns_leave_a_reachable_route_across_twelve_volleys() -> void:
	var boss: BossDef = preload("res://data/bosses/forge_core.tres")
	var p := boss.phases[0].patterns[0]
	var pool := field.pools[ENEMY]
	var reachable: Array[int] = [360]
	for volley in 12:
		field.cancel_all(ENEMY)
		for gun in boss.gun_offsets.size():
			var source := ORIGIN + boss.scaled_gun_offset(gun)
			PatternRunner.fire(p, field, ENEMY, source, TARGET, volley * p.spin_deg, 2.0)
		var next: Array[int] = []
		# At a fixed plane 500px ahead of both guns, allow at most 96px of
		# travel between volleys. Test whole rays, regardless of arrival time.
		for y in range(120, 601, 8):
			var probe := Vector2(pool.pos[0].x - 500.0, y)
			var clear := true
			for i in pool.count:
				if absf((probe - pool.pos[i]).cross(pool.vel[i].normalized())) < 30.0:
					clear = false
					break
			if clear:
				for prev in reachable:
					if absi(y - prev) <= 96:
						next.append(y)
						break
		reachable = next
	assert_false(reachable.is_empty(), "the two banks never close off every reachable lane")


func test_hatch_bursts_braid_across_aim_then_replay_exactly() -> void:
	var hatch: EnemyDef = preload("res://data/enemies/hatch.tres")
	var world := WorldContext.new()
	world.bullets = field
	world.player_pos = TARGET
	var first := PackedVector2Array()
	for run in 2:
		var gun: Emitter = add_child_autofree(Emitter.new())
		gun.position = ORIGIN
		gun.configure(hatch.patterns, hatch.fire_interval)
		gun.scripted = true
		gun.trigger_volley(world)
		assert_eq(field.count(ENEMY), 2, "only the first pair leaves immediately")
		for tick in 40:
			gun.tick(1.0 / 60.0, world)
		var pool := field.pools[ENEMY]
		var velocities := pool.vel.slice(0, pool.count)
		assert_eq(velocities.size(), 8)
		assert_gt(velocities[0].y, velocities[1].y)
		assert_lt(velocities[4].y, velocities[5].y, "the strands exchange sides")
		if run == 0:
			first = velocities
		else:
			assert_eq(velocities, first)
		field.cancel_all(ENEMY)


func test_forge_waves_separate_by_size_and_reacquire_after_spin() -> void:
	var boss: BossDef = preload("res://data/bosses/forge_core.tres")
	var wave := boss.phases[0].patterns[0]
	PatternRunner.fire(wave, field, ENEMY, ORIGIN, TARGET, 90.0, 0.0, 1.2)
	var pool := field.pools[ENEMY]
	assert_lt(field.get_def(pool.def_index[0]).radius, field.get_def(pool.def_index[1]).radius)
	assert_gt(pool.vel[0].length(), pool.vel[1].length() * 1.4)
	assert_almost_eq(pool.vel[1].length(), wave.speed * 1.2, 0.01)
	var aimed := boss.phases[1].patterns[0]
	var headings := PatternRunner.headings_for(aimed, ORIGIN, TARGET, 144.0, 0.0)
	assert_almost_eq(absf(headings[1]), 180.0, 0.01, "old sweep cannot turn the aimed volley away")


func test_core_warden_flower_rotates_without_flattening() -> void:
	var boss: BossDef = preload("res://data/bosses/core_warden.tres")
	var flower := boss.phases[0].patterns[1]
	PatternRunner.fire(flower, field, ENEMY, ORIGIN, TARGET)
	PatternRunner.fire(flower, field, ENEMY, ORIGIN, TARGET, flower.spin_deg)
	var pool := field.pools[ENEMY]
	assert_gt(pool.vel[0].length(), 1.5 * pool.vel[2].length())
	assert_almost_eq(pool.vel[0].length(), pool.vel[4].length(), 0.01)
	assert_gt(pool.vel[0].angle_to(pool.vel[flower.count]), 0.1)
	for i in flower.count:
		assert_almost_eq(pool.vel[i].length(), pool.vel[flower.count + i].length(), 0.01)
