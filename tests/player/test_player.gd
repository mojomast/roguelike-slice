extends GutTest
## The player scene is composed from components and reacts to rules.

const PLAYER := preload("res://src/player/player.tscn")


func _player() -> Entity:
	var p: Entity = PLAYER.instantiate()
	add_child_autofree(p)
	var c := p.get_component(PlayerController) as PlayerController
	c.receiver.setup(preload("res://data/power_bar/classic.tres"), RuleSet.new())
	return p


func test_scene_is_composed_from_components() -> void:
	var p := _player()
	for type in [SkinnedSprite, Health, PlayerController, Hitbox, PowerUpReceiver, WeaponSystem, OptionTrail]:
		assert_not_null(p.get_component(type), "player has %s" % type.get_global_name())


func test_speed_levels_add_speed() -> void:
	var c := _player().get_component(PlayerController) as PlayerController
	var base := c.speed()
	c.receiver.bar.levels[&"speed"] = 2
	assert_almost_eq(c.speed(), base + PlayerController.SPEED_PER_LEVEL * 2.0, 0.01)


func test_shield_absorbs_hits() -> void:
	var c := _player().get_component(PlayerController) as PlayerController
	c.shield_hp = 2
	assert_true(c.hit(Vector2.ZERO))
	assert_true(c.hit(Vector2.ZERO))
	assert_false(c.hit(Vector2.ZERO), "shield gone, hit is lethal")


func test_glass_cannon_grows_hitbox() -> void:
	var p := _player()
	var c := p.get_component(PlayerController) as PlayerController
	var u := UpgradeDef.new()
	u.effects = {"hitbox_mult": 1.5}
	var rules := RuleSet.new()
	rules.apply(u)
	c.apply_rules(rules)
	assert_almost_eq((p.get_component(Hitbox) as Hitbox).radius, PlayerController.HITBOX_RADIUS * 1.5, 0.01)
