extends GutTest
## Fusion-tinted player fire: while a Fusion Core recipe is active the player
## team's bullet instances take on the recipe colour; enemy bullets never do,
## and the tint fades back out when the recipe clears.

const ROUND := preload("res://data/bullets/enemy_round.tres")
const SHOT := preload("res://data/bullets/player_shot.tres")
const RECIPE := &"hemo_pulse"

var combat: CombatSpace
var field: BulletField
var old_skin: String
var old_art: SkinDef
var old_hero: SkinDef


func before_each() -> void:
	old_skin = SkinLibrary.current().id
	old_art = SkinLibrary.level_art
	old_hero = SkinLibrary.protagonist
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	SkinLibrary.set_level_art(null, null)
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	add_child(field)
	field.set_process(false)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()
	SkinLibrary.set_level_art(old_art, old_hero)
	SkinLibrary.select(old_skin)


func _recipe_color() -> Color:
	var recipe := FusionLibrary.recipe(RECIPE)
	assert_not_null(recipe, "recipe %s exists" % RECIPE)
	return recipe.color


func _fuse(id: StringName) -> void:
	EventBus.fusion_changed.emit(PackedStringArray(["kinetic", "pierce"]), PackedStringArray(), id)


func _instance_color(def: BulletDef) -> Color:
	field.sync_render()
	return field.instance_color(def)


func _spawn_both() -> void:
	field.spawn(SHOT, Vector2(100, 300), Vector2(900, 0), BulletField.Team.PLAYER)
	field.spawn(ROUND, Vector2(600, 300), Vector2(-100, 0), BulletField.Team.ENEMY)


func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func test_no_recipe_keeps_def_colours() -> void:
	_spawn_both()
	assert_false(field.player_tint.is_active())
	assert_eq(_instance_color(SHOT), SHOT.color)
	assert_eq(_instance_color(ROUND), ROUND.color)


func test_player_bullets_take_the_recipe_colour() -> void:
	_spawn_both()
	var target := _recipe_color()
	_fuse(RECIPE)
	field.player_tint.advance(1.0)
	var tinted := _instance_color(SHOT)
	assert_ne(tinted, SHOT.color, "player shot is tinted")
	assert_lt(_dist(tinted, target), _dist(SHOT.color, target), "tint moves toward the recipe colour")
	assert_gt(tinted.r, tinted.g, "red recipe reads red on the shot")


func test_enemy_bullets_are_never_tinted() -> void:
	_spawn_both()
	_fuse(RECIPE)
	field.player_tint.advance(1.0)
	assert_eq(_instance_color(ROUND), ROUND.color, "enemy bullets keep their colour")


func test_tint_blends_in_over_time() -> void:
	_spawn_both()
	_fuse(RECIPE)
	field.player_tint.advance(PlayerShotTint.FADE_IN * 0.5)
	var half := field.player_tint.amount
	assert_gt(half, 0.0)
	assert_lt(half, 1.0, "tint eases in, not a hard cut")
	field.player_tint.advance(PlayerShotTint.FADE_IN)
	assert_almost_eq(field.player_tint.amount, 1.0, 0.0001)


func test_tint_resets_when_the_recipe_clears() -> void:
	_spawn_both()
	_fuse(RECIPE)
	field.player_tint.advance(1.0)
	_fuse(&"")
	assert_eq(field.player_tint.recipe_id, &"")
	field.player_tint.advance(1.0)
	assert_false(field.player_tint.is_active())
	assert_eq(_instance_color(SHOT), SHOT.color, "shot colour restored")


func test_unknown_recipe_is_ignored() -> void:
	_fuse(&"no_such_recipe")
	field.player_tint.advance(1.0)
	assert_false(field.player_tint.is_active())


func test_run_start_clears_the_tint() -> void:
	_fuse(RECIPE)
	field.player_tint.advance(1.0)
	EventBus.run_started.emit(7)
	assert_false(field.player_tint.is_active())


func test_skinned_bullets_tint_from_white() -> void:
	var tint := PlayerShotTint.new()
	tint.set_recipe(RECIPE)
	tint.advance(1.0)
	var c := tint.apply(Color.WHITE, true)
	assert_ne(c, Color.WHITE)
	assert_gt(c.r, c.b, "white sprite shifts toward the red recipe")
