extends GutTest
## Runtime wiring for VfxTintProfile colour-role remaps in the VFX spawn path:
## tagged VfxDefs pick up the active level tint's role colour without
## duplicating defs, while untagged defs and level 1 keep base colours.

const LEVEL_1_TINT_PATH := "res://data/vfx/tints/neon_synthwave.tres"
const LEVEL_2_TINT_PATH := "res://data/vfx/tints/hardsurface_pixel.tres"
const EXPLOSION_ROLE := &"explosion"
const EXPLOSION_IDS: Array[StringName] = [&"explode_small", &"explode_medium", &"explode_boss"]

var bus: VfxBus


func before_each() -> void:
	VFX.use_tint(null)
	bus = add_child_autofree(VfxBus.new())


func after_each() -> void:
	if is_instance_valid(bus):
		bus.use_tint(null)
	VFX.use_tint(null)


func _active_instance(id: StringName) -> VfxInstance:
	for child in bus.get_children():
		if child is VfxInstance:
			var inst := child as VfxInstance
			if inst.active and inst.def != null and inst.def.id == id:
				return inst
	return null


func test_pool_applies_role_color_from_tint() -> void:
	var green_fire := Color(0.25, 2.2, 0.45, 1.0)
	var violet_fire := Color(1.8, 0.35, 2.2, 1.0)

	var tint_a := VfxTintProfile.new()
	tint_a.color_roles = {EXPLOSION_ROLE: green_fire}
	bus.use_tint(tint_a)

	var h1 := bus.play(&"explode_small", Vector2(100, 100))
	assert_gt(h1, 0)
	var inst := _active_instance(&"explode_small")
	assert_not_null(inst)
	assert_gt(inst.blocks.size(), 0)
	for b: VfxBlock in inst.blocks:
		if b.running:
			assert_eq(b.tint(), green_fire, "started block receives active tint role colour")

	bus.stop(h1, true)

	var tint_b := VfxTintProfile.new()
	tint_b.color_roles = {EXPLOSION_ROLE: violet_fire}
	bus.use_tint(tint_b)

	var h2 := bus.play(&"explode_small", Vector2(120, 100))
	assert_gt(h2, 0)
	var reused := _active_instance(&"explode_small")
	assert_not_null(reused)
	for b: VfxBlock in reused.blocks:
		if b.running:
			assert_eq(b.tint(), violet_fire, "reused pooled instance picks up updated tint role colour")


func test_untagged_defs_keep_base_color() -> void:
	var green_fire := Color(0.25, 2.2, 0.45, 1.0)
	var custom_base := Color(0.4, 0.8, 1.6, 1.0)

	var remap_tint := VfxTintProfile.new()
	remap_tint.color_roles = {EXPLOSION_ROLE: green_fire}
	bus.use_tint(remap_tint)

	var untagged_def := bus.get_def(&"hit_spark")
	assert_not_null(untagged_def)
	assert_eq(VfxInstance.color_role_for(untagged_def), &"")

	var h1 := bus.play(&"hit_spark", Vector2(50, 50))
	assert_gt(h1, 0)
	var inst := _active_instance(&"hit_spark")
	assert_not_null(inst)
	for b: VfxBlock in inst.blocks:
		if b.running:
			assert_eq(b.tint(), Color.WHITE, "untagged def keeps default white tint")
	bus.stop(h1, true)

	var h2 := bus.play(&"hit_spark", Vector2(60, 50), {"color": custom_base})
	assert_gt(h2, 0)
	var inst2 := _active_instance(&"hit_spark")
	assert_not_null(inst2)
	for b: VfxBlock in inst2.blocks:
		if b.running:
			assert_eq(b.tint(), custom_base, "untagged def preserves caller base colour")
	bus.stop(h2, true)

	var level1_tint := load(LEVEL_1_TINT_PATH) as VfxTintProfile
	assert_not_null(level1_tint)
	assert_true(level1_tint.color_roles.is_empty(), "level 1 tint has no role remaps")
	bus.use_tint(level1_tint)

	var h3 := bus.play(&"explode_small", Vector2(80, 50))
	assert_gt(h3, 0)
	var inst3 := _active_instance(&"explode_small")
	assert_not_null(inst3)
	for b: VfxBlock in inst3.blocks:
		if b.running:
			assert_eq(b.tint(), Color.WHITE, "level 1 explosion keeps base colour")


func test_level_2_tint_remaps_explosions() -> void:
	var level2_tint := load(LEVEL_2_TINT_PATH) as VfxTintProfile
	assert_not_null(level2_tint)

	var expected := level2_tint.resolve_color(EXPLOSION_ROLE, Color.WHITE)
	assert_ne(expected, Color.WHITE, "level 2 tint remaps explosion role")
	assert_gt(expected.r, 1.0, "explosion remap is hot/overbright")
	assert_gt(expected.r, expected.g, "explosion remap is warm orange-white (r > g)")
	assert_gt(expected.g, expected.b, "explosion remap is warm orange-white (g > b)")

	bus.use_tint(level2_tint)
	for id: StringName in EXPLOSION_IDS:
		var def := bus.get_def(id)
		assert_not_null(def, "%s exists" % id)
		assert_eq(VfxInstance.color_role_for(def), EXPLOSION_ROLE, "%s tagged with explosion role" % id)
		var h := bus.play(id, Vector2(200, 200))
		assert_gt(h, 0)
		var inst := _active_instance(id)
		assert_not_null(inst)
		var checked := 0
		for b: VfxBlock in inst.blocks:
			if b.running:
				assert_eq(b.tint(), expected, "%s block receives level 2 explosion colour" % id)
				checked += 1
		assert_gt(checked, 0, "%s started at least one block" % id)
		bus.stop(h, true)
