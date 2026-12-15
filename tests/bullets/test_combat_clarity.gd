extends GutTest

const PATH := "user://test_bb_clarity.cfg"
var ctx := WorldContext.new()
var field: BulletField
var combat: CombatSpace
var old_access: AccessibilityOptions
var old_motion: bool


func before_each() -> void:
	old_access = AccessibilityOptions.live
	AccessibilityOptions.live = AccessibilityOptions.new()
	old_motion = Settings.reduced_motion()
	Settings.instance().reduced_motion_enabled = false
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	ctx.bullets = field
	add_child(field)


func after_each() -> void:
	field.free()
	combat.dispose()
	Settings.instance().reduced_motion_enabled = old_motion
	AccessibilityOptions.live = old_access
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_shared_def_stays_above_reflected_shots_and_reuses_batches() -> void:
	var def := BulletDef.new()
	field.spawn(def, Vector2.ZERO, Vector2.ZERO, BulletField.Team.ENEMY)
	field.sync_render()
	var enemy := field.get_child(0) as MultiMeshInstance2D
	field.spawn(def, Vector2.ZERO, Vector2.ZERO, BulletField.Team.PLAYER)
	for i in 150:
		field.spawn(def, Vector2.ZERO, Vector2.ZERO, BulletField.Team.ENEMY)
	field.sync_render()
	var friendly := field.get_child(1) as MultiMeshInstance2D
	assert_gt(enemy.z_index, friendly.z_index)
	assert_eq(field.get_child_count(), 2)
	assert_lt(field.instance_color(def).a, 0.5)
	assert_eq(field.instance_color(def, 1).a, 1.0)
	field.clear(BulletField.Team.ENEMY)
	field.sync_render()
	assert_eq(field.instance_color(def).a, 1.0)
	assert_eq(enemy.multimesh.visible_instance_count, 0)


func test_five_distinct_cues_survive_motion_reduction_and_contrast_change() -> void:
	for kind: int in ProjectileClass.ALL_KINDS:
		var def := BulletDef.new()
		def.id = StringName("cue_%d" % kind)
		def.interaction = kind
		field.spawn(def, Vector2.ZERO, Vector2.ZERO, BulletField.Team.ENEMY)
	field.sync_render()
	var star := (field.get_child(4) as MultiMeshInstance2D).material as ShaderMaterial
	assert_ne(float(star.get_shader_parameter("spin")), 0.0)
	Settings.instance().reduced_motion_enabled = true
	AccessibilityOptions.live.high_contrast_bullets = true
	field.sync_render()
	var distinct := {}
	for child: MultiMeshInstance2D in field.get_children():
		var mat := child.material as ShaderMaterial
		distinct[mat.get_shader_parameter("silhouette")] = true
		assert_eq(float(mat.get_shader_parameter("pulse_hz")), 0.0)
		assert_eq(float(mat.get_shader_parameter("spin")), 0.0)
		assert_true(bool(mat.get_shader_parameter("contrast")))
	assert_eq(distinct.size(), 5)


func test_backdrop_follows_world_density_without_disturbing_crossfade() -> void:
	var backdrop := ParallaxBackdrop.new()
	add_child(backdrop)
	var layer := Parallax2D.new()
	backdrop.add_child(layer)
	backdrop.layers.append(layer)
	layer.modulate.a = 0.4
	var def := BulletDef.new()
	for i in 150:
		field.spawn(def, Vector2.ZERO, Vector2.ZERO, BulletField.Team.ENEMY)
	backdrop._process(2.0)
	assert_lt(layer.modulate.r, 0.6)
	assert_almost_eq(layer.modulate.a, 0.4, 0.001)
	field.clear()
	backdrop._process(2.0)
	assert_eq(layer.modulate.r, 1.0)
	AccessibilityOptions.live.combat_clarity = true
	backdrop._process(2.0)
	assert_lt(layer.modulate.r, 0.8)
	backdrop.free()


func test_access_page_preset_round_trips_and_dims_sparse_fire() -> void:
	var shell := MetaShell.new()
	shell.access = AccessibilityOptions.live
	var overlay := MetaOverlay.new()
	overlay.shell = shell
	add_child(overlay)
	overlay._sync_access()
	assert_false(overlay.clarity_toggle.button_pressed)
	overlay.clarity_toggle.button_pressed = true
	assert_eq(shell.access.save(PATH), OK)
	var loaded := AccessibilityOptions.new()
	assert_eq(loaded.load(PATH), OK)
	assert_true(loaded.combat_clarity)
	assert_false(loaded.high_contrast_bullets)
	var def := BulletDef.new()
	field.spawn(def, Vector2.ZERO, Vector2.ZERO, BulletField.Team.PLAYER)
	field.sync_render()
	assert_lt(field.instance_color(def).a, 0.8)
	overlay.free()
	shell.free()
