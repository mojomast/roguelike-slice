extends GutTest

var combat: CombatSpace
var field: BulletField
var world: WorldContext


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	world = WorldContext.new()
	world.bullets = field


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _emitter(interval: float, telegraph: float = 0.0) -> Emitter:
	var e: Emitter = add_child_autofree(Emitter.new())
	e.position = Vector2(800, 300)
	var p: PatternDef = load("res://data/patterns/boss_ring.tres")
	e.configure([p] as Array[PatternDef], interval, 0.2)
	e.telegraph = telegraph
	return e


func test_fires_on_interval() -> void:
	var e := _emitter(0.5)
	for i in 60:
		e.tick(1.0 / 60.0, world)
	assert_eq(e.shots_fired, 2, "t=0.2 and t=0.7")
	assert_gt(field.count(BulletField.Team.ENEMY), 0)


func test_telegraph_precedes_fire() -> void:
	var e := _emitter(1.0, 0.15)
	watch_signals(e)
	for i in 4:
		e.tick(1.0 / 60.0, world)
	assert_signal_emitted(e, "telegraphed")
	assert_eq(e.shots_fired, 0)


func test_silent_off_screen() -> void:
	var e := _emitter(0.1)
	e.position = Vector2(1500, 300)
	for i in 60:
		e.tick(1.0 / 60.0, world)
	assert_eq(e.shots_fired, 0)
