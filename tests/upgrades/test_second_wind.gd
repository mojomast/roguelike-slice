extends GutTest
## UPG-5: the Second Wind card regrows shield hits after a quiet streak.
## shield_regen_time defaults to 0.0, which leaves the classic shield alone.

const PLAYER := preload("res://src/player/player.tscn")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const STEP := 1.0 / 60.0


func _rules(effects: Dictionary = {}) -> RuleSet:
	var r := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		r.apply(u)
	return r


func _player(rules: RuleSet) -> PlayerController:
	var p: Entity = PLAYER.instantiate()
	add_child_autofree(p)
	var c := p.get_component(PlayerController) as PlayerController
	c.receiver.setup(LAYOUT, rules)
	return c


func _tick(controller: PlayerController, world: WorldContext, seconds: float) -> void:
	for i in int(round(seconds / STEP)):
		controller.tick(STEP, world)


func test_shield_regen_default_off() -> void:
	assert_eq(RuleSet.DEFAULTS["shield_regen_time"], 0.0, "the card is off by default")
	var rules := RuleSet.new()
	var c := _player(rules)
	var world := WorldContext.new()
	world.rules = rules
	c.shield_hp = 1
	_tick(c, world, 30.0)
	assert_eq(c.shield_hp, 1, "without the card a lost hit never comes back")


func test_shield_regenerates_after_quiet_time() -> void:
	var rules := _rules({"shield_regen_time": 1.0})
	var c := _player(rules)
	var world := WorldContext.new()
	world.rules = rules
	c.shield_hp = 1
	_tick(c, world, 0.9)
	assert_eq(c.shield_hp, 1, "no regen before the quiet streak completes")
	_tick(c, world, 0.2)
	assert_eq(c.shield_hp, 2, "one hit returns after shield_regen_time")
	_tick(c, world, 1.1)
	assert_eq(c.shield_hp, 3, "quiet streaks keep stacking hits")
	_tick(c, world, 5.0)
	assert_eq(c.shield_hp, rules.i("shield_hits"), "regen never passes the compiled shield_hits")


func test_shield_regen_resets_on_hit() -> void:
	var rules := _rules({"shield_regen_time": 1.0})
	var c := _player(rules)
	var world := WorldContext.new()
	world.rules = rules
	c.shield_hp = 2
	_tick(c, world, 0.6)
	assert_true(c.hit(Vector2.ZERO), "the shield absorbs the hit")
	assert_eq(c.shield_hp, 1)
	_tick(c, world, 0.9)
	assert_eq(c.shield_hp, 1, "the hit restarted the quiet streak")
	_tick(c, world, 0.2)
	assert_eq(c.shield_hp, 2, "the full quiet streak is needed again")
