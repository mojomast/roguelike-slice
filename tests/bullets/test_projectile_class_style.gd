extends GutTest
## Projectile-class readability: every interaction class gets a distinct shape
## and outline, classes stay distinguishable without colour, and reduced motion
## removes animation only.

const STYLES := preload("res://data/vfx/projectile_class_styles.tres")


func _outline_signature(style: Dictionary) -> String:
	return "%.2f:%s" % [float(style["outline_px"]), str(style["outline_dash"])]


func _no_colour_signature(style: Dictionary) -> String:
	return "%s|%s" % [String(style["shape_key"]), _outline_signature(style)]


func test_every_class_has_a_distinct_shape_and_outline() -> void:
	var shapes: Array[String] = []
	var outlines: Array[String] = []
	for kind: int in ProjectileClass.ALL_KINDS:
		var style := ProjectileClassStyle.style_for(STYLES, kind)
		var shape := String(style["shape_key"])
		assert_ne(shape, "", "class %d has a shape key" % kind)
		assert_gt(float(style["outline_px"]), 0.0, "class %d has a visible outline" % kind)
		shapes.append(shape)
		outlines.append(_outline_signature(style))
	var unique_shapes: Dictionary = {}
	var unique_outlines: Dictionary = {}
	for s: String in shapes:
		unique_shapes[s] = true
	for o: String in outlines:
		unique_outlines[o] = true
	assert_eq(unique_shapes.size(), ProjectileClass.ALL_KINDS.size(), "every class has its own shape")
	assert_eq(unique_outlines.size(), ProjectileClass.ALL_KINDS.size(), "every class has its own outline")
	assert_eq(STYLES.entries.size(), ProjectileClass.ALL_KINDS.size(), "data has one entry per kind")


func test_classes_differ_without_colour() -> void:
	var seen: Dictionary = {}
	for kind: int in ProjectileClass.ALL_KINDS:
		var style := ProjectileClassStyle.style_for(STYLES, kind)
		var sig := _no_colour_signature(style)
		assert_false(seen.has(sig), "class %d differs from earlier classes without colour" % kind)
		seen[sig] = true
	var reflectable := ProjectileClassStyle.style_for(STYLES, ProjectileClass.Kind.REFLECTABLE)
	assert_gt(float(reflectable["pulse_hz"]), 0.0, "reflectable pulses as hit-me-back cue")
	var unreflectable := ProjectileClassStyle.style_for(STYLES, ProjectileClass.Kind.UNREFLECTABLE)
	assert_eq(unreflectable["shape_key"], &"spike", "unreflectable reads as spiked dodge-only shape")
	assert_eq(float(unreflectable["pulse_hz"]), 0.0, "unreflectable does not pulse")
	assert_false(
		_no_colour_signature(ProjectileClassStyle.style_for(STYLES, ProjectileClass.Kind.ABSORBABLE))
			== _no_colour_signature(reflectable)
			or _no_colour_signature(ProjectileClassStyle.style_for(STYLES, ProjectileClass.Kind.ABSORBABLE))
				== _no_colour_signature(unreflectable),
		"absorbable is distinct from reflectable and unreflectable"
	)
	var unknown := ProjectileClassStyle.style_for(STYLES, 999)
	var cancellable := ProjectileClassStyle.style_for(STYLES, ProjectileClass.Kind.CANCELLABLE)
	assert_eq(_no_colour_signature(unknown), _no_colour_signature(cancellable), "unknown kinds fall back to cancellable")


func test_reduced_motion_disables_animation_only() -> void:
	for kind: int in ProjectileClass.ALL_KINDS:
		var normal := ProjectileClassStyle.presented(STYLES, kind, false)
		var reduced := ProjectileClassStyle.presented(STYLES, kind, true)
		assert_eq(normal, ProjectileClassStyle.style_for(STYLES, kind), "normal presentation matches style_for for %d" % kind)
		assert_eq(reduced["shape_key"], normal["shape_key"], "reduced motion keeps shape for %d" % kind)
		assert_eq(reduced["outline_px"], normal["outline_px"], "reduced motion keeps outline width for %d" % kind)
		assert_eq(reduced["outline_dash"], normal["outline_dash"], "reduced motion keeps outline dash for %d" % kind)
		assert_eq(reduced["secondary_tint"], normal["secondary_tint"], "reduced motion keeps tint for %d" % kind)
		assert_eq(float(reduced["pulse_hz"]), 0.0, "reduced motion stops pulse for %d" % kind)
		assert_eq(float(reduced["spin_deg_per_s"]), 0.0, "reduced motion stops spin for %d" % kind)
