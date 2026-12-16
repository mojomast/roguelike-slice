extends GutTest


func test_missile_trail_keeps_turn_then_fades_after_impact() -> void:
	var trails := RailTrailView.new()
	var pool := RailWeaponPool.new(1)
	var p := pool.acquire(&"missile", Vector3(0, 0, 4))
	p.trail = RailWeaponStyle.new().effect(&"missile_trail", Color.WHITE)
	trails.sample(pool.live, 0.0)
	p.position = Vector3(0, 0, 5)
	trails.sample(pool.live, 0.1)
	p.position = Vector3(1, 0, 6)
	trails.sample(pool.live, 0.2)
	assert_eq(trails.live[0].points[0], Vector3(0, 0, 4))
	assert_eq(trails.live[0].points[1], Vector3(0, 0, 5))
	assert_eq(trails.live[0].points[2], Vector3(1, 0, 6))
	pool.clear()
	trails.sample(pool.live, 0.5)
	assert_eq(trails.live.size(), 1, "Detached trail survives impact")
	trails.sample(pool.live, 1.0)
	assert_eq(trails.live.size(), 0, "Authored tail lifetime expires")


func test_recycled_missile_does_not_reuse_detached_trail_identity() -> void:
	var trails := RailTrailView.new()
	var pool := RailWeaponPool.new(1)
	var p := pool.acquire(&"missile", Vector3(0, 0, 4))
	var style := RailWeaponStyle.new()
	p.trail = style.effect(&"missile_trail", Color.WHITE)
	var first := int(p.serial)
	trails.sample(pool.live, 0.0)
	pool.clear()
	p = pool.acquire(&"missile", Vector3(2, 0, 4))
	p.trail = style.effect(&"missile_trail", Color.WHITE)
	trails.sample(pool.live, 0.1)
	assert_ne(int(p.serial), first)
	assert_eq(trails.live.size(), 2)
	assert_eq(trails.live[0].points[0], Vector3(0, 0, 4))
	assert_eq(trails.live[1].points[0], Vector3(2, 0, 4))
