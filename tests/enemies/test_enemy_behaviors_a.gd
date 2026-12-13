extends GutTest
## BHV-1: standalone enemy AI behaviours. Each behaviour is a pure state
## machine fed a context dictionary, with no scene tree, wall clock or global
## RNG, so identical seeded input always produces identical intents.

const DT := 1.0 / 60.0
const BOUNDS := Rect2(0, 0, 1280, 720)


func _ctx(pos: Vector2, player_pos: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	return {"pos": pos, "player_pos": player_pos, "bounds": BOUNDS, "rng": rng}


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_strafe_stays_in_lane_bounds() -> void:
	var b := StrafeBehavior.new()
	b.setup({"speed": 120.0, "lane_width": 80.0, "fire_cone_deg": 25.0})
	var pos := Vector2(900, 360)
	var rng := _rng(3)
	var low := pos.y
	var high := pos.y
	var reversals := 0
	var last_dir := 0.0
	for i in 600:
		var out := b.step(_ctx(pos, Vector2(200, 360), rng), DT)
		var vel: Vector2 = out["velocity"]
		if not is_zero_approx(vel.y):
			var dir := signf(vel.y)
			if not is_zero_approx(last_dir) and dir != last_dir:
				reversals += 1
			last_dir = dir
		pos += vel * DT
		low = minf(low, pos.y)
		high = maxf(high, pos.y)

	assert_gt(reversals, 0, "the strafe reverses at the lane edges")
	assert_gte(low, 320.0 - 0.5, "the lane floor holds")
	assert_lte(high, 400.0 + 0.5, "the lane ceiling holds")
	assert_almost_eq(low, 320.0, 0.5, "the strafe sweeps the whole lane")
	assert_almost_eq(high, 400.0, 0.5, "the strafe sweeps the whole lane")

	var ahead := b.step(_ctx(pos, pos + Vector2(-200, 0), rng), DT)
	assert_true(ahead["fire"], "it fires at a player inside the forward cone")
	var behind := b.step(_ctx(pos, pos + Vector2(200, 0), rng), DT)
	assert_false(behind["fire"], "it holds fire at a player behind it")


func test_charge_telegraphs_then_dashes() -> void:
	var b := ChargeBehavior.new()
	b.setup({
		"idle": 0.1,
		"telegraph": 0.35,
		"dash_speed": 400.0,
		"dash_distance": 200.0,
		"recover": 0.2,
	})
	var pos := Vector2(900, 300)
	var telegraph_player := Vector2(200, 360)
	var rng := _rng(11)

	var guard := 0
	while b.phase != ChargeBehavior.Phase.TELEGRAPH and guard < 120:
		var idle_out := b.step(_ctx(pos, telegraph_player, rng), DT)
		assert_eq(idle_out["velocity"], Vector2.ZERO, "idle holds still")
		assert_false(idle_out["fire"], "idle does not fire")
		guard += 1
	assert_eq(b.phase, ChargeBehavior.Phase.TELEGRAPH, "the charge reaches its telegraph")

	guard = 0
	while b.phase == ChargeBehavior.Phase.TELEGRAPH and guard < 120:
		var tele_out := b.step(_ctx(pos, telegraph_player, rng), DT)
		assert_eq(tele_out["velocity"], Vector2.ZERO, "the telegraph holds still")
		assert_false(tele_out["fire"], "the telegraph does not fire")
		guard += 1
	assert_eq(b.phase, ChargeBehavior.Phase.DASH, "the telegraph ends in a dash")

	# The player moves after the telegraph; the dash must not steer towards it.
	var moved_player := Vector2(200, 650)
	var captured := (telegraph_player - pos).normalized()
	var dash := b.step(_ctx(pos, moved_player, rng), DT)
	var vel: Vector2 = dash["velocity"]
	assert_almost_eq(vel.length(), 400.0, 0.001, "the dash runs at dash speed")
	assert_gt(vel.normalized().dot(captured), 0.999,
		"the dash heads at the position captured when the telegraph ended")
	assert_false(dash["fire"], "the dash does not fire")
	var next_dash := b.step(_ctx(pos + Vector2(5, 0), moved_player, rng), DT)
	assert_eq(next_dash["velocity"], vel, "the dash never steers mid-flight")


func test_charge_ends_done() -> void:
	var b := ChargeBehavior.new()
	b.setup({})
	var pos := Vector2(900, 300)
	var rng := _rng(5)
	var out: Dictionary = {}
	var guard := 0
	while guard < 1800:
		out = b.step(_ctx(pos, Vector2(200, 360), rng), DT)
		if bool(out["done"]):
			break
		guard += 1

	assert_true(out["done"], "the charge finishes inside 30 seconds")
	assert_eq(b.phase, ChargeBehavior.Phase.DONE, "it ends in the done phase")
	assert_eq(out["velocity"], Vector2.ZERO, "a finished charge holds still")
	assert_false(out["fire"], "a finished charge does not fire")

	var again := b.step(_ctx(pos, Vector2(200, 360), rng), DT)
	assert_true(again["done"], "done stays done on later steps")


func test_behaviors_are_deterministic() -> void:
	var strafe_a := StrafeBehavior.new()
	strafe_a.setup({"randomize_direction": true})
	var strafe_b := StrafeBehavior.new()
	strafe_b.setup({"randomize_direction": true})
	var rng_a := _rng(42)
	var rng_b := _rng(42)
	var pos_a := Vector2(1000, 360)
	var pos_b := pos_a
	for i in 180:
		var out_a := strafe_a.step(_ctx(pos_a, Vector2(200, 300), rng_a), DT)
		var out_b := strafe_b.step(_ctx(pos_b, Vector2(200, 300), rng_b), DT)
		var vel_a: Vector2 = out_a["velocity"]
		var vel_b: Vector2 = out_b["velocity"]
		assert_eq(vel_a, vel_b, "strafe velocity matches on step %d" % i)
		assert_eq(out_a["fire"], out_b["fire"], "strafe fire matches on step %d" % i)
		assert_eq(out_a["done"], out_b["done"], "strafe done matches on step %d" % i)
		pos_a += vel_a * DT
		pos_b += vel_b * DT
	assert_eq(pos_a, pos_b, "the seeded strafe ends in the same place")

	var charge_a := ChargeBehavior.new()
	charge_a.setup({"idle": 0.05, "telegraph": 0.2})
	var charge_b := ChargeBehavior.new()
	charge_b.setup({"idle": 0.05, "telegraph": 0.2})
	var crng_a := _rng(7)
	var crng_b := _rng(7)
	var start := Vector2(880, 320)
	for i in 240:
		var ca := charge_a.step(_ctx(start, Vector2(200, 360), crng_a), DT)
		var cb := charge_b.step(_ctx(start, Vector2(200, 360), crng_b), DT)
		var cva: Vector2 = ca["velocity"]
		var cvb: Vector2 = cb["velocity"]
		assert_eq(cva, cvb, "charge velocity matches on step %d" % i)
		assert_eq(ca["fire"], cb["fire"], "charge fire matches on step %d" % i)
		assert_eq(ca["done"], cb["done"], "charge done matches on step %d" % i)
		assert_eq(charge_a.phase, charge_b.phase, "charge phase matches on step %d" % i)
