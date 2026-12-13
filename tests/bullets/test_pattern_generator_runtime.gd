extends GutTest
## PatternRunner turns PatternGenerators resources into live bullets,
## including shots that wait in BulletField until their delay elapses.


const ROSE := preload("res://data/patterns/gen_rose.tres")
const SINE := preload("res://data/patterns/gen_sine.tres")


var _combat: CombatSpace


func _field() -> BulletField:
	_combat = CombatSpace.new()
	var field := BulletField.new()
	field.setup(_combat)
	return field


func _release(field: BulletField) -> void:
	field.dispose()
	field.free()
	if _combat != null:
		_combat.dispose()
		_combat = null


func test_rose_volley_spawns_through_the_runner() -> void:
	var field := _field()
	var shots := PatternGenerators.rose(int(ROSE.generator_a), ROSE.count, ROSE.speed)
	var slow := 0
	var fast := 0
	for shot in shots:
		var entry: Dictionary = shot
		if float(entry["speed"]) < ROSE.speed - 0.1:
			slow += 1
		else:
			fast += 1
	assert_gt(slow, 0, "a rose is not a flat ring")
	assert_gt(fast, 0, "some petals keep the base speed")
	var spawned := PatternRunner.fire(ROSE, field, BulletField.Team.ENEMY, Vector2(800, 300),
		Vector2(200, 360), 0.0, 0.0, 1.0, SeededRng.new(1))
	assert_eq(spawned, shots.size(), "every rose shot reaches the field")
	assert_eq(field.count(BulletField.Team.ENEMY), shots.size())
	_release(field)


func test_sine_column_delays_spawn_until_step() -> void:
	var field := _field()
	var spawned := PatternRunner.fire(SINE, field, BulletField.Team.ENEMY, Vector2(800, 300),
		Vector2(200, 360), 0.0, 0.0, 1.0, SeededRng.new(1))
	assert_eq(spawned, SINE.count, "the runner accepts the whole column")
	assert_lt(field.count(BulletField.Team.ENEMY), SINE.count, "later shots are still waiting")
	field.step(0.2)
	assert_eq(field.count(BulletField.Team.ENEMY), SINE.count, "step releases the delayed shots")
	_release(field)
