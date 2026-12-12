extends GutTest
## HOOK-1: the merged batch 1 systems are wired into normal play.

const PLAYER := preload("res://src/player/player.tscn")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const VFX_UTIL := preload("res://tests/vfx/vfx_test_util.gd")
const TMP_PATH := "user://test_feature_hookup_settings.cfg"


class FireIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.make(Vector2.ZERO, true, false)


var _settings: Settings
var _old_path: String
var _old_shake: float
var _old_motion: bool


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_shake = _settings.screen_shake
	_old_motion = _settings.reduced_motion_enabled
	_settings.path = TMP_PATH


func after_each() -> void:
	_settings.screen_shake = _old_shake
	_settings.reduced_motion_enabled = _old_motion
	_settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _upgrade(effects: Dictionary) -> UpgradeDef:
	var def := UpgradeDef.new()
	def.effects = effects
	return def


func _ids(cards: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for card in cards:
		var def: UpgradeDef = card
		out.append(def.id)
	return out


func test_pincer_telegraph_has_vfx_def() -> void:
	assert_eq(StageDirector.PINCER_TELEGRAPH_VFX, &"pincer_telegraph")
	assert_true(VFX.has_def(StageDirector.PINCER_TELEGRAPH_VFX), "the pincer warning has a VfxDef")
	var def: VfxDef = VFX.get_def(StageDirector.PINCER_TELEGRAPH_VFX)
	assert_not_null(def)
	assert_has(VFX_UTIL.block_kinds(def), &"glow_sprite")

	var move := MoveDef.new()
	move.kind = MoveDef.Kind.LINEAR
	move.velocity = Vector2(-220.0, 0.0)
	var enemy := EnemyDef.new()
	enemy.id = &"hook_pincer"
	enemy.display_name = "Hook Pincer"
	enemy.move = move
	var wave := WaveDef.new()
	wave.time = 0.5
	wave.enemy = enemy
	wave.count = 4
	wave.interval = 0.2
	wave.formation = WaveDef.Formation.PINCER
	wave.y = 0.5
	wave.mirrorable = false
	var stage := StageDef.new()
	stage.id = &"hook_pincer_stage"
	stage.display_name = "Hook Pincer Stage"
	stage.duration = 5.0
	var waves: Array[WaveDef] = [wave]
	stage.waves = waves

	var emitted: Array[StringName] = []
	var handler := func(id: StringName, _pos: Vector2, _rot: float) -> void:
		emitted.append(id)
	EventBus.vfx_requested.connect(handler)
	var director := StageDirector.new()
	director.start(stage, SeededRng.new(3), 0.0)
	for i in 240:
		director.tick(1.0 / 60.0, 0)
	EventBus.vfx_requested.disconnect(handler)
	assert_has(emitted, StageDirector.PINCER_TELEGRAPH_VFX, "pincer waves warn with the new id")


func test_spread_formation_upgrade_sets_rule() -> void:
	var card: UpgradeDef = load("res://data/upgrades/spread_formation.tres")
	assert_not_null(card)
	assert_eq(card.effects.get("option_formation"), "spread")
	assert_eq(RuleSet.DEFAULTS.get("option_formation"), "", "the default keeps legacy option mode")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("option_formation"), "spread")
	assert_eq(rules.s("option_mode"), "trail", "the legacy mode is untouched")


func test_option_angles_reach_weapon_system() -> void:
	var root: Node2D = add_child_autofree(Node2D.new())
	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	root.add_child(field)
	var player: Entity = PLAYER.instantiate()
	root.add_child(player)
	var controller := player.get_component(PlayerController) as PlayerController
	var world := WorldContext.new()
	world.bullets = field
	world.combat = combat
	world.spawn_root = root
	var rules := RuleSet.from_upgrades([_upgrade({"option_formation": "spread"})])
	world.rules = rules
	controller.receiver.setup(LAYOUT, rules)
	controller.receiver.bar.levels[&"option"] = 3
	controller.apply_rules(rules)
	controller.intent_source = FireIntent.new()
	controller.tick(1.0 / 60.0, world)

	var pool := field.pools[BulletField.Team.PLAYER]
	assert_eq(pool.count, 4, "the ship and three options each fire")
	var angles := controller.options.option_angles()
	assert_eq(angles.size(), 3)
	var expected: Array[float] = [0.0]
	expected.append_array(angles)
	for i in pool.count:
		assert_almost_eq(pool.vel[i].angle(), expected[i], 0.01,
			"origin %d fires along its option angle" % i)
	field.dispose()
	combat.dispose()


func test_ripple_upgrade_rewires_laser() -> void:
	var card: UpgradeDef = load("res://data/upgrades/ripple_laser.tres")
	assert_not_null(card)
	assert_true("weapon" in card.tags, "the card counts as a weapon draft")
	assert_eq(card.effects.get("laser_weapon"), "ripple")
	var rules := RuleSet.from_upgrades([card])
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"laser"] = 1
	assert_eq(bar.weapon_for_group(&"main", "shot_weapon"), &"ripple")
	var weapon := WeaponLibrary.get_weapon(&"ripple")
	assert_not_null(weapon)
	assert_eq(weapon.kind, WeaponDef.Kind.RIPPLE)


func test_run_controller_wires_draft_picker() -> void:
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	var rc := main.get_node("RunController") as RunController
	var picker := main.get_node("UI/DraftPicker") as DraftPicker
	get_tree().paused = false
	EventBus.start_requested.emit(7)
	assert_eq(rc.state, RunController.State.PLAYING)

	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.DRAFT)
	var offer: Array = rc.get("_offer")
	assert_gte(offer.size(), 1)
	assert_not_null(picker.get("_registry"), "the picker got the run registry")
	assert_not_null(picker.get("_rng"), "the picker got the run's seeded draft rng")
	assert_eq(_ids(picker.current_offer()), _ids(offer))

	picker.reroll()
	assert_eq(_ids(rc.get("_offer")), _ids(picker.current_offer()),
		"a reroll updates the controller's offer")

	var lives: int = rc.world.lives
	picker.shards = DraftPicker.SHARDS_PER_SHIP
	picker.skip()
	assert_eq(rc.world.lives, lives + 1, "three shards buy one ship")
	assert_false(picker.visible)
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(rc.run.sector, 1, "a skip advances like a pick")
	get_tree().paused = false


func test_reduced_motion_disables_shake_and_punch() -> void:
	_settings.reduced_motion_enabled = true
	_settings.screen_shake = 1.0
	var cam: CameraRig = add_child_autofree(CameraRig.new())
	cam.add_trauma(1.0)
	cam.advance(1.0 / 60.0)
	assert_almost_eq(cam.offset.length(), 0.0, 0.001, "reduced motion disables shake")
	cam.zoom_punch(0.08)
	cam.advance(0.0)
	assert_almost_eq(cam.zoom.x, 1.0, 0.001, "reduced motion disables zoom punch")

	var stack: PostStack = add_child_autofree(PostStack.new())
	EventBus.post_pulse_requested.emit(0.02, 0.5, 0.2)
	assert_almost_eq(float(stack.get("_chroma_peak")), 0.0, 0.001, "no chroma pulse")
	assert_almost_eq(float(stack.get("_flash_peak")), 0.0, 0.001, "no screen flash")


