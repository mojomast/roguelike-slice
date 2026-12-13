extends GutTest
## Level palettes are data: data/levels/palettes/<id>.tres, applied to
## Palette by LevelLibrary. This guards the shipped colours before they reach
## the placeholder art, VFX and HUD: every component is a real number in a
## sane range, and each level's accent reads clearly against its background.

## LevelPalette documents values above 1.0 as intentional HDR bloom input, so
## the ceiling is generous rather than 1.0.
const MAX_COMPONENT := 4.0
## Euclidean RGB distance a bright accent must keep from the background.
const MIN_ACCENT_DISTANCE := 0.35


func after_each() -> void:
	LevelLibrary.reset()


func test_every_level_has_a_valid_palette() -> void:
	var levels := LevelLibrary.all()
	assert_gt(levels.size(), 0, "shipped levels exist")
	for level: LevelDef in levels:
		assert_not_null(level.palette, "%s references a palette" % level.id)
		if level.palette == null:
			continue
		assert_false(String(level.palette.id).is_empty(),
			"%s palette names itself" % level.id)
		var colours := _palette_colours(level.palette)
		var names := _palette_colour_names()
		for i in colours.size():
			_assert_colour_in_range(colours[i], "%s palette %s" % [level.id, names[i]])


func test_palette_ids_are_unique() -> void:
	var ids := {}
	for level: LevelDef in LevelLibrary.all():
		if level.palette == null:
			continue
		assert_false(ids.has(level.palette.id),
			"%s palette id '%s' is unique" % [level.id, level.palette.id])
		ids[level.palette.id] = true


func test_every_palette_accent_differs_from_background() -> void:
	for level: LevelDef in LevelLibrary.all():
		if level.palette == null:
			continue
		var accent := level.palette.player_accent
		var bg := level.palette.bg
		var distance := _rgb_distance(accent, bg)
		assert_gte(distance, MIN_ACCENT_DISTANCE,
			"%s accent (%.2f,%.2f,%.2f) stands out from its background by %.2f"
				% [level.id, accent.r, accent.g, accent.b, distance])
		assert_gt(_luminance(accent), _luminance(bg),
			"%s accent is brighter than its background" % level.id)


func _assert_colour_in_range(colour: Color, context: String) -> void:
	var components: Array[float] = [colour.r, colour.g, colour.b]
	for component: float in components:
		assert_true(is_finite(component), "%s has a finite component" % context)
		assert_between(component, 0.0, MAX_COMPONENT,
			"%s component %.3f is in range" % [context, component])
	assert_true(is_finite(colour.a), "%s has a finite alpha" % context)
	assert_between(colour.a, 0.0, 1.0, "%s alpha %.3f is in range" % [context, colour.a])


func _rgb_distance(a: Color, b: Color) -> float:
	return Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b))


func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _palette_colour_names() -> Array[String]:
	return [
		"bg", "player", "player_accent", "option", "player_bullet", "laser",
		"missile", "enemy", "enemy_alt", "enemy_bullet", "enemy_bullet_alt",
		"boss", "core", "capsule", "shield", "gold", "danger", "text",
		"text_dim",
	]


func _palette_colours(p: LevelPalette) -> Array[Color]:
	return [
		p.bg, p.player, p.player_accent, p.option, p.player_bullet, p.laser,
		p.missile, p.enemy, p.enemy_alt, p.enemy_bullet, p.enemy_bullet_alt,
		p.boss, p.core, p.capsule, p.shield, p.gold, p.danger, p.text,
		p.text_dim,
	]
