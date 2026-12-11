extends GutTest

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


func _world(player: Vector2) -> WorldContext:
	var w := WorldContext.new()
	w.bullets = field
	w.combat = combat
	w.player_pos = player
	return w


func test_dodges_an_incoming_bullet() -> void:
	var w := _world(Vector2(300, 360))
	field.spawn(preload("res://data/bullets/enemy_big.tres"), Vector2(330, 360), Vector2(-260, 0), BulletField.Team.ENEMY)
	var intent := Autopilot.new().read(w, false)
	assert_ne(intent.move.y, 0.0, "steps off the bullet's line")


func test_always_fires_and_is_deterministic() -> void:
	var w := _world(Vector2(300, 360))
	field.spawn(preload("res://data/bullets/enemy_round.tres"), Vector2(420, 380), Vector2(-200, 0), BulletField.Team.ENEMY)
	var a := Autopilot.new().read(w, false)
	var b := Autopilot.new().read(w, false)
	assert_true(a.fire)
	assert_eq(a.move, b.move)


func test_buys_a_wanted_power_up() -> void:
	var bar := PowerBar.new(preload("res://data/power_bar/classic.tres"), RuleSet.new())
	bar.collect()
	var intent := Autopilot.new(bar).read(_world(Vector2(300, 360)), true)
	assert_true(intent.power, "speed is always wanted early")
