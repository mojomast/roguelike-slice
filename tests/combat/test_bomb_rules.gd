extends GutTest

## Half the diagonal of the 1280x720 playfield, measured from its centre.
const SCREEN_HALF_DIAGONAL := 734.0


func test_bomb_clears_bullets_and_grants_iframes() -> void:
	var bomb := BombRules.new()
	bomb.configure(3, 3)
	var now_s := 12.0
	var result: Dictionary = bomb.use(now_s)
	assert_true(bool(result.get("ok", false)), "a stocked bomb fires")
	var radius := float(result.get("clear_radius", 0.0))
	assert_gt(radius, SCREEN_HALF_DIAGONAL, "the clear radius reaches the screen corners")
	var bullet_spots: Array[Vector2] = [
		Vector2(-640.0, -360.0),
		Vector2(640.0, -360.0),
		Vector2(-640.0, 360.0),
		Vector2(640.0, 360.0),
		Vector2(0.0, 0.0),
	]
	for spot in bullet_spots:
		assert_true(spot.length() <= radius, "a bullet at %s is inside the clear" % spot)
	assert_almost_eq(float(result.get("iframes_until", 0.0)), now_s + BombRules.IFRAMES_S, 0.001, "the bomb grants its iframe window")
	assert_eq(int(result.get("damage", 0)), BombRules.BOMB_DAMAGE, "the bomb reports its screen damage")
	assert_almost_eq(bomb.iframes_until(), now_s + BombRules.IFRAMES_S, 0.001, "the rule state keeps the iframe deadline")


func test_bomb_stock_and_cap() -> void:
	var bomb := BombRules.new()
	bomb.configure(2, 3)
	assert_eq(bomb.stock(), 2, "configure sets the starting stock")
	assert_eq(bomb.add(5), 3, "adding bombs clamps to max stock")
	assert_eq(bomb.stock(), 3)
	assert_eq(bomb.add(-10), 0, "adding negative bombs clamps to empty")
	assert_eq(bomb.stock(), 0)
	bomb.reset_run()
	assert_eq(bomb.stock(), 2, "reset_run restores the configured stock")
	var result: Dictionary = bomb.use(4.0)
	assert_true(bool(result.get("ok", false)))
	assert_eq(bomb.stock(), 1, "firing a bomb spends exactly one charge")


func test_auto_bomb_on_lethal_hit_option() -> void:
	var bomb := BombRules.new()
	bomb.configure(4, 4)
	assert_false(bomb.on_lethal_hit(0.0), "auto-bomb is off by default")
	assert_eq(bomb.stock(), 4, "a disabled auto-bomb spends nothing")
	bomb.set_auto_bomb(true)
	assert_true(bomb.on_lethal_hit(0.0), "an enabled auto-bomb saves a lethal hit")
	assert_eq(bomb.stock(), 4 - BombRules.AUTO_BOMB_PENALTY, "the save burns the penalty cost")
	assert_false(bomb.on_lethal_hit(0.0), "a second lethal hit cannot double-spend inside the window")
	bomb.configure(1, 4)
	bomb.set_auto_bomb(true)
	assert_false(bomb.on_lethal_hit(10.0), "a save needs enough stock for the penalty")
	assert_eq(bomb.stock(), 1, "a refused save spends nothing")


func test_cannot_bomb_while_active() -> void:
	var bomb := BombRules.new()
	bomb.configure(3, 3)
	var now_s := 5.0
	var first: Dictionary = bomb.use(now_s)
	assert_true(bool(first.get("ok", false)), "the first bomb fires")
	var second: Dictionary = bomb.use(now_s + BombRules.ACTIVE_S * 0.5)
	assert_false(bool(second.get("ok", false)), "a bomb cannot fire while one is active")
	assert_eq(int(second.get("damage", 0)), 0, "a refused bomb reports no damage")
	assert_eq(bomb.stock(), 2, "a refused bomb spends nothing")
	var later: Dictionary = bomb.use(now_s + BombRules.ACTIVE_S)
	assert_true(bool(later.get("ok", false)), "a bomb is available once the active window ends")
	assert_eq(bomb.stock(), 1)
