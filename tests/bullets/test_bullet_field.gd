extends GutTest

const ROUND := preload("res://data/bullets/enemy_round.tres")
const SHOT := preload("res://data/bullets/player_shot.tres")

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	add_child(field)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func test_spawn_step_and_count_per_team() -> void:
	field.spawn(ROUND, Vector2(600, 300), Vector2(-100, 0), BulletField.Team.ENEMY)
	field.spawn(SHOT, Vector2(100, 300), Vector2(900, 0), BulletField.Team.PLAYER)
	assert_eq(field.count(BulletField.Team.ENEMY), 1)
	assert_eq(field.count(BulletField.Team.PLAYER), 1)
	assert_eq(field.count(), 2)
	field.step(0.5)
	assert_eq(field.count(), 2)


func test_bullets_leaving_the_screen_are_culled() -> void:
	field.spawn(ROUND, Vector2(20, 300), Vector2(-600, 0), BulletField.Team.ENEMY)
	for i in 30:
		field.step(1.0 / 60.0)
	assert_eq(field.count(BulletField.Team.ENEMY), 0)


func test_one_multimesh_per_bullet_type() -> void:
	field.spawn(ROUND, Vector2(600, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	field.spawn(ROUND, Vector2(610, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	field.spawn(SHOT, Vector2(100, 300), Vector2.ZERO, BulletField.Team.PLAYER)
	field.sync_render()
	var meshes := field.find_children("*", "MultiMeshInstance2D", true, false)
	assert_eq(meshes.size(), 2, "two bullet types -> two MultiMeshInstance2D")


func test_take_hits_removes_bullets_and_reports_damage() -> void:
	field.spawn(ROUND, Vector2(500, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	field.spawn(ROUND, Vector2(900, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	var hits := field.take_hits(BulletField.Team.ENEMY, Vector2(502, 300), 4.0, 1)
	assert_eq(hits.size(), 1)
	assert_almost_eq(float(hits[0].damage), ROUND.damage, 0.001)
	assert_eq(field.count(BulletField.Team.ENEMY), 1)


func test_graze_counts_without_removing() -> void:
	field.spawn(ROUND, Vector2(500, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	assert_eq(field.graze(BulletField.Team.ENEMY, Vector2(520, 300), 26.0), 1)
	assert_eq(field.count(BulletField.Team.ENEMY), 1)


func test_cancel_in_radius_and_all() -> void:
	for i in 5:
		field.spawn(ROUND, Vector2(400 + i * 10, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	field.spawn(ROUND, Vector2(1000, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	assert_eq(field.cancel_in_radius(BulletField.Team.ENEMY, Vector2(420, 300), 40.0).size(), 5)
	assert_eq(field.cancel_all(BulletField.Team.ENEMY).size(), 1)
	assert_eq(field.count(), 0)


func test_capacity_is_respected() -> void:
	var spawned := 0
	for i in BulletField.PLAYER_CAPACITY + 10:
		if field.spawn(SHOT, Vector2(300, 300), Vector2.ZERO, BulletField.Team.PLAYER):
			spawned += 1
	assert_eq(spawned, BulletField.PLAYER_CAPACITY)
