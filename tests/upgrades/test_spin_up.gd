extends GutTest
## UPG-4: the Spin-Up card shortens weapon cooldowns while fire is held,
## ramping in over spin_up_time seconds and dropping back once the trigger is
## released for more than a quarter second.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const STEP := 1.0 / 60.0

var combat: CombatSpace
var field: BulletField
var world: WorldContext
var weapons: WeaponSystem
var root: Node2D
var bar: PowerBar


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	root = add_child_autofree(Node2D.new())
	root.add_child(field)
	world = WorldContext.new()
	world.bullets = field
	world.combat = combat
	world.spawn_root = root
	bar = PowerBar.new(LAYOUT, world.rules)


func after_each() -> void:
	weapons.stop_beams()
	field.dispose()
	combat.dispose()


func _make(effects: Dictionary = {}) -> void:
	var rules := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		rules.apply(u)
	world.rules = rules
	bar = PowerBar.new(LAYOUT, rules)
	weapons = WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)


func _tick(seconds: float, firing: bool) -> void:
	var origins: Array[Vector2] = [Vector2(200, 300)]
	for i in int(round(seconds / STEP)):
		weapons.update(STEP, world, firing, origins, bar)


func test_spin_up_default_off() -> void:
	assert_eq(RuleSet.DEFAULTS["spin_up_max"], 0.0, "the card is off by default")
	assert_eq(RuleSet.DEFAULTS["spin_up_time"], 2.0, "two second ramp by default")
	_make({})
	_tick(2.0, true)
	var plain := weapons.shots_fired
	_make({"spin_up_max": 0.0})
	_tick(2.0, true)
	assert_eq(weapons.shots_fired, plain, "a zero spin_up_max keeps the classic fire rate")
	assert_eq(weapons._spin_up, 0.0, "the ramp never advances with the card off")


func test_spin_up_ramps_fire_rate_while_holding() -> void:
	_make({"spin_up_max": 1.0, "spin_up_time": 1.0})
	_tick(1.0, true)
	assert_almost_eq(weapons._spin_up, 1.0, 0.02, "the ramp reaches the full spin_up_time")
	var spun := weapons.shots_fired
	_tick(1.0, true)
	var fast := weapons.shots_fired - spun
	_tick(0.5, false)
	var cold := weapons.shots_fired
	_tick(1.0, true)
	var slow := weapons.shots_fired - cold
	assert_gt(fast, slow, "a fully spun-up gun out-fires one climbing from cold")


func test_spin_up_resets_when_fire_released() -> void:
	_make({"spin_up_max": 1.0, "spin_up_time": 2.0})
	_tick(1.0, true)
	assert_almost_eq(weapons._spin_up, 1.0, 0.05, "halfway up the two second ramp")
	_tick(0.2, false)
	assert_almost_eq(weapons._spin_up, 1.0, 0.05, "a short gap keeps the ramp alive")
	_tick(0.1, false)
	assert_eq(weapons._spin_up, 0.0, "releasing past a quarter second resets the ramp")
	_tick(0.5, true)
	assert_almost_eq(weapons._spin_up, 0.5, 0.05, "the ramp builds again from zero")
