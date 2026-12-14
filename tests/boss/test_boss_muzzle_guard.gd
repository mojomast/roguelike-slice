extends GutTest
## LIVE-BOSSES: a gun holds fire while the player is point-blank at its muzzle
## and resumes when they leave, so a scaled-forward gun cannot spawn a volley on
## top of the player.

const DT := 1.0 / 60.0

var combat: CombatSpace
var field: BulletField
var world: WorldContext


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	world = WorldContext.new()
	world.bullets = field
	world.combat = combat
	world.player_alive = true


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _fight(def: BossDef) -> Array:
	var b := BossFactory.build(def)
	add_child_autofree(b)
	var brain := b.get_component(BossBrain) as BossBrain
	world.player_pos = Vector2(100, 360)
	for i in int(ceil((def.phases[0].entrance_time + 1.5) / DT)):
		brain.tick(DT, world)
	return [b, brain]


func test_gun_is_held_while_player_is_point_blank_and_released_after() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var pair := _fight(def)
	var b: Entity = pair[0]
	var brain: BossBrain = pair[1]
	var gun := brain.emitters()[0]
	assert_true(gun.enabled, "gun is live in a normal fight")
	world.player_pos = gun.global_position + Vector2(def.muzzle_safe_radius * 0.5, 0.0)
	brain.tick(DT, world)
	assert_false(gun.enabled, "gun holds fire with the player on the muzzle")
	world.player_pos = Vector2(100, 360)
	brain.tick(DT, world)
	assert_true(gun.enabled, "gun resumes once the player backs off")
	assert_not_null(b)


func test_guard_is_off_when_the_radius_is_zero() -> void:
	var def := load("res://data/bosses/gatekeeper.tres").duplicate() as BossDef
	def.muzzle_safe_radius = 0.0
	var pair := _fight(def)
	var brain: BossBrain = pair[1]
	var gun := brain.emitters()[0]
	world.player_pos = gun.global_position
	brain.tick(DT, world)
	assert_true(gun.enabled, "no guard, no hold")
