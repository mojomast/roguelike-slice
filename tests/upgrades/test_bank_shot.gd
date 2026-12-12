extends GutTest
## UPG-6: the Bank Shot card lets player shots reflect off the top and bottom
## of the play area a limited number of times. Off by default, and enemy
## bullets never bank.

const SHOT := preload("res://data/bullets/player_shot.tres")
const ROUND := preload("res://data/bullets/enemy_round.tres")
const STEP := 1.0 / 60.0
const PLAYER := BulletField.Team.PLAYER
const ENEMY := BulletField.Team.ENEMY

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	# A short play area keeps each traversal quick inside the shot's lifetime.
	field.play_bounds = Rect2(0, 0, 1280, 100)
	field.bounds = Rect2(0, 0, 1280, 100)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _rules(effects: Dictionary = {}) -> RuleSet:
	var r := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		r.apply(u)
	field.rules = r
	return r


func _pool() -> BulletPool:
	return field.pools[PLAYER]


func test_bank_shot_default_off() -> void:
	assert_eq(RuleSet.DEFAULTS["shot_bounces"], 0, "the card is off until drafted")
	_rules()
	field.spawn(SHOT, Vector2(300, 50), Vector2(0, -400), PLAYER)
	for i in 20:
		field.step(STEP)
	assert_eq(field.count(PLAYER), 0, "a classic shot leaves the top edge")


func test_player_shots_bounce_off_top_and_bottom() -> void:
	_rules({"shot_bounces": 2})

	field.spawn(SHOT, Vector2(300, 50), Vector2(0, -400), PLAYER)
	for i in 20:
		field.step(STEP)
	assert_eq(field.count(PLAYER), 1, "the shot stays in play")
	assert_gt(_pool().vel[0].y, 0.0, "it reflects downward off the top")
	assert_true(_pool().pos[0].y >= field.play_bounds.position.y, "it comes back inside the top edge")

	field.clear()
	field.spawn(SHOT, Vector2(300, 50), Vector2(0, 400), PLAYER)
	for i in 20:
		field.step(STEP)
	assert_eq(field.count(PLAYER), 1, "the shot stays in play at the bottom")
	assert_lt(_pool().vel[0].y, 0.0, "it reflects upward off the bottom")
	assert_true(_pool().pos[0].y <= field.play_bounds.end.y, "it comes back inside the bottom edge")

	field.clear()
	field.spawn(ROUND, Vector2(300, 50), Vector2(0, -400), ENEMY)
	for i in 20:
		field.step(STEP)
	assert_eq(field.count(ENEMY), 0, "enemy bullets never bank")


func test_bounce_count_is_limited() -> void:
	_rules({"shot_bounces": 2})
	field.spawn(SHOT, Vector2(300, 50), Vector2(0, -400), PLAYER)

	for i in 20:
		field.step(STEP)
	assert_eq(field.count(PLAYER), 1)
	assert_eq(_pool().bounces[0], 1, "one reflection off the top")

	for i in 8:
		field.step(STEP)
	assert_eq(field.count(PLAYER), 1)
	assert_eq(_pool().bounces[0], 2, "a second reflection off the bottom")

	for i in 20:
		field.step(STEP)
	assert_eq(field.count(PLAYER), 0, "with both bounces spent the next edge lets it go")
