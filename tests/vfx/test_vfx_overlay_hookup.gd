extends GutTest
## Main scene hookup tests for the F9 VFX performance overlay (VFX-13B).

const MAIN_SCENE := preload("res://src/core/main.tscn")


func after_each() -> void:
	VFX.use_tint(null)


func test_main_scene_has_hidden_vfx_overlay() -> void:
	var main: Node = add_child_autofree(MAIN_SCENE.instantiate())
	var node: Node = main.get_node_or_null("VfxOverlay")
	assert_not_null(node, "main.tscn contains a VfxOverlay child")
	assert_true(node is VfxOverlay, "VfxOverlay uses vfx_overlay.gd")
	var overlay: VfxOverlay = node as VfxOverlay
	assert_false(overlay.visible, "VfxOverlay starts hidden by default")
	assert_gt(overlay.layer, GlowSetup.CANVAS_MAX_LAYER, "VfxOverlay renders above glow")
	assert_null(overlay.vfx_bus, "vfx_bus left unset so it resolves the VFX autoload")

	var snap: Dictionary = overlay.snapshot()
	assert_true(bool(snap["vfx_available"]), "VfxOverlay resolves /root/VFX autoload")

	EventBus.film_mode_changed.emit(true)
	assert_false(overlay.visible, "film mode does not show VfxOverlay")
	EventBus.film_mode_changed.emit(false)

	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = VfxOverlay.TOGGLE_KEY
	overlay._unhandled_input(ev)
	assert_true(overlay.visible, "F9 toggles VfxOverlay visible")
	overlay._unhandled_input(ev)
	assert_false(overlay.visible, "second F9 hides VfxOverlay again")
	main.get_tree().paused = false


func test_overlay_gets_bullet_field_from_world() -> void:
	var main: Node = add_child_autofree(MAIN_SCENE.instantiate())
	var world: GameWorld = main.get_node("World") as GameWorld
	var overlay: VfxOverlay = main.get_node("VfxOverlay") as VfxOverlay

	assert_not_null(world.bullets, "GameWorld creates its BulletField")
	assert_eq(overlay.bullet_field, world.bullets, "VfxOverlay.bullet_field is wired to GameWorld.bullets")

	var bdef := BulletDef.new()
	bdef.id = &"test_hookup_bullet"
	world.bullets.spawn(bdef, Vector2(200, 200), Vector2(180, 0), BulletField.Team.PLAYER)

	var snap: Dictionary = overlay.snapshot()
	assert_true(bool(snap["bullets_available"]), "overlay sees wired BulletField")
	assert_eq(int(snap["live_bullets"]), 1, "overlay reads live bullet count from GameWorld")

	world.bullets.clear()
	assert_eq(int(overlay.snapshot()["live_bullets"]), 0, "bullet count returns to 0 after clear")

	var standalone_world: GameWorld = add_child_autofree(GameWorld.new())
	assert_not_null(standalone_world.bullets, "standalone GameWorld works without VfxOverlay")
	main.get_tree().paused = false
