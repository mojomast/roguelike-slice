extends GutTest

const Util := preload("res://tests/vfx/vfx_test_util.gd")
const GALLERY_SCENE := preload("res://tools/vfx_gallery.tscn")


func test_overlay_reads_pool_counts() -> void:
	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var overlay: VfxOverlay = add_child_autofree(VfxOverlay.new())
	overlay.vfx_bus = bus

	assert_false(overlay.visible, "overlay starts hidden until F9")
	overlay.toggle()
	assert_true(overlay.visible, "toggle opens overlay")

	bus.play(&"hit_spark", Vector2(100, 100))
	bus.play(&"hit_spark", Vector2(140, 100))
	bus.play(&"explode_small", Vector2(200, 100))

	overlay.refresh()
	var snap: Dictionary = overlay.snapshot()
	var pools: Dictionary = snap["vfx_pools"]
	assert_true(bool(snap["vfx_available"]), "overlay sees VfxBus")
	assert_eq(int(snap["vfx_total_alive"]), 3, "total live VFX matches played count")
	assert_eq(int(pools.get(&"hit_spark", 0)), 2, "hit_spark pool count")
	assert_eq(int(pools.get(&"explode_small", 0)), 1, "explode_small pool count")
	assert_gt(int(snap["live_particles"]), 0, "live particles counted from active emitter blocks")
	assert_false(bool(snap["bullets_available"]), "degrades gracefully without BulletField")
	assert_eq(int(snap["live_bullets"]), 0, "live bullets is 0 when absent")

	var combat := CombatSpace.new()
	var bullets: BulletField = add_child_autofree(BulletField.new())
	bullets.setup(combat)
	var bdef := BulletDef.new()
	bdef.id = &"test_overlay_bullet"
	bullets.spawn(bdef, Vector2(100, 100), Vector2(200, 0), BulletField.Team.PLAYER)
	bullets.spawn(bdef, Vector2(120, 100), Vector2(200, 0), BulletField.Team.ENEMY)
	overlay.bullet_field = bullets

	var snap_with_bullets: Dictionary = overlay.snapshot()
	assert_true(bool(snap_with_bullets["bullets_available"]), "overlay sees BulletField")
	assert_eq(int(snap_with_bullets["live_bullets"]), 2, "overlay reads live bullet count")

	for i in 20:
		overlay.record_frame_ms(float(i + 1))
	assert_almost_eq(overlay.frame_time_p95_ms(), 19.0, 0.01, "p95 nearest-rank over 1..20 ms")

	Util.tick_all(bus, 2.5)
	var after: Dictionary = overlay.snapshot()
	assert_eq(int(after["vfx_total_alive"]), 0, "pool counts drop to 0 after effects finish")
	bullets.dispose()
	combat.dispose()


func test_gallery_lists_every_def() -> void:
	var gallery: VfxGallery = add_child_autofree(GALLERY_SCENE.instantiate() as VfxGallery)
	var listed: Array[StringName] = gallery.listed_def_ids()
	var defs: Array[Resource] = ResourceDirectory.load_all(VfxBus.DEFS_DIR)
	assert_eq(listed.size(), defs.size(), "gallery lists exact number of VfxDefs")
	for res in defs:
		var def: VfxDef = res as VfxDef
		assert_has(listed, def.id, "gallery lists VfxDef '%s'" % def.id)

	var includes: PackedStringArray = gallery.listed_shader_includes()
	var disk_includes: int = 0
	for f in DirAccess.get_files_at(VfxGallery.SHADER_LIB_DIR):
		if f.ends_with(".gdshaderinc"):
			disk_includes += 1
			assert_has(includes, f, "swatch page includes '%s'" % f)
	assert_eq(includes.size(), disk_includes, "swatch page lists every shader include")

	gallery.set_page(VfxGallery.Page.SWATCHES)
	assert_eq(gallery.current_page(), VfxGallery.Page.SWATCHES)
	gallery.set_page(VfxGallery.Page.EFFECTS)
	assert_eq(gallery.current_page(), VfxGallery.Page.EFFECTS)
	assert_gt(int(gallery.overlay().snapshot()["vfx_total_alive"]), 0, "gallery replays effects on grid")
