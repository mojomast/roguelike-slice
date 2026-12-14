extends GutTest
## Crimson Vein gore pass: death leaves a visible splat on the body, gibs draw
## the gore atlas, and the neon field thins to red motes on level 3.


const TMP_PATH := "user://test_crimson_vein_gore.cfg"

var _settings: Settings
var _old_path: String
var _old_intensity: int
var _old_tint: VfxTintProfile


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_intensity = _settings.gore_intensity
	_old_tint = VfxBus.tint
	_settings.path = TMP_PATH
	_settings.gore_intensity = 3
	LevelLibrary.reset()


func after_each() -> void:
	_settings.gore_intensity = _old_intensity
	_settings.path = _old_path
	LevelLibrary.reset()
	VFX.use_tint(_old_tint)
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _open_gate() -> void:
	var tint := VfxTintProfile.new()
	tint.id = &"test_blood"
	tint.color_roles = {&"blood": Color(0.7, 0.03, 0.04, 1.0)}
	VFX.use_tint(tint)


func test_death_leaves_a_decal_on_the_body() -> void:
	_open_gate()
	var gore := add_child_autofree(GoreSystem.new()) as GoreSystem
	var decals := gore.get_node("GoreDecals") as GoreDecals
	var at := Vector2(460, 280)
	EventBus.enemy_destroyed.emit(&"dart", at, 10)
	var on_body := false
	for i in decals.live_count():
		if decals.decal_position(i).distance_to(at) < 80.0:
			on_body = true
	assert_true(on_body, "a death splat stays on the body, not only on the floor")
	assert_gt(gore.particles.live_gibs(), 0, "the death still throws gibs")
	assert_lte(decals.live_count(), decals.decal_cap(), "body splats stay inside the decal cap")


func test_gibs_draw_the_gore_atlas() -> void:
	_open_gate()
	var gore := add_child_autofree(GoreSystem.new()) as GoreSystem
	var batch := gore.particles.get_node("GibBatch") as MultiMeshInstance2D
	assert_not_null(batch, "gibs have their own draw")
	assert_not_null(batch.texture, "the gib draw uses the gore atlas")
	assert_gte(batch.texture.get_width(), 64, "the atlas holds the four gib sprites")
	var decals := gore.get_node("GoreDecals") as GoreDecals
	var splats := decals.get_node("DecalBatch") as MultiMeshInstance2D
	assert_not_null(splats.texture, "decals sample the splat atlas")
	assert_eq(splats.texture.get_width(), 512, "four 128px splats sit in one atlas")


func test_body_splats_never_grow_the_pool() -> void:
	_open_gate()
	var gore := add_child_autofree(GoreSystem.new()) as GoreSystem
	var decals := gore.get_node("GoreDecals") as GoreDecals
	for i in 40:
		EventBus.enemy_destroyed.emit(&"dart", Vector2(180.0 + float(i), 240), 5)
	assert_eq(decals.live_count(), decals.decal_cap(), "repeated deaths recycle the oldest decal")
	assert_lte(gore.particles.live_gibs(), gore.particles.gib_budget())


func test_crimson_vein_motes_are_sparse_and_red() -> void:
	var level := LevelLibrary.by_id(&"level_3")
	assert_not_null(level, "level 3 loads")
	LevelLibrary.activate(level)
	var field := add_child_autofree(GpuField.new()) as GpuField
	assert_eq(field.mote_stride(), GpuField.CRIMSON_STRIDE, "level 3 keeps one mote in ten")
	assert_gt(field.mote_stride(), 1, "the white storm is thinned on the blood level")
	var color := field.mote_color()
	assert_gt(color.r, color.g, "crimson motes are red, not white or cyan")
	assert_gt(color.r, color.b)
	field.advance(1.0 / 60.0)
	assert_eq(field.live_count(), field.capacity(), "thinning does not resize the pool")
	LevelLibrary.reset()
	var other := add_child_autofree(GpuField.new()) as GpuField
	assert_eq(other.mote_stride(), 1, "other levels keep the full storm")
