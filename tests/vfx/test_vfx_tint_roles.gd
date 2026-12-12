extends GutTest
## Colour-role remaps on VfxTintProfile recolour tagged VfxDef roles per level
## without duplicating VfxDefs, while an empty map keeps base colours.


func test_tint_remaps_named_color_roles() -> void:
	var base_fire := Color(2.2, 1.0, 0.35, 1.0)
	var green_fire := Color(0.25, 2.2, 0.45, 1.0)
	var base_plasma := Color(0.3, 1.5, 2.4, 1.0)
	var violet_plasma := Color(1.8, 0.35, 2.2, 1.0)

	var t := VfxTintProfile.new()
	t.color_roles = {
		&"explosion": green_fire,
		"plasma": violet_plasma,
	}

	assert_eq(t.resolve_color(&"explosion", base_fire), green_fire)
	assert_eq(t.resolve_color(&"plasma", base_plasma), violet_plasma)
	assert_eq(t.resolve_color(&"shield", base_fire), base_fire)
	assert_eq(t.resolve_color(&"", base_fire), base_fire)
	assert_eq(VfxTintProfile.resolve_color_for(t, &"explosion", base_fire), green_fire)
	assert_eq(VfxTintProfile.resolve_color_for(null, &"explosion", base_fire), base_fire)


func test_empty_remap_keeps_base_color() -> void:
	var base_fire := Color(2.2, 1.0, 0.35, 1.0)
	var t := VfxTintProfile.new()

	assert_true(t.color_roles.is_empty())
	assert_eq(t.resolve_color(&"explosion", base_fire), base_fire)
	assert_eq(t.resolve_color(&"", base_fire), base_fire)
	assert_eq(VfxTintProfile.resolve_color_for(t, &"explosion", base_fire), base_fire)
