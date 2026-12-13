extends GutTest
## Palette maps a LevelPalette onto the shared static colours. Tests cover the
## defaults (all opaque, every named role distinct), a custom palette mapping,
## glow preserving alpha, and apply(null) restoring the defaults.

const ROLE_NAMES: Array[StringName] = [
	&"BG", &"PLAYER", &"PLAYER_ACCENT", &"OPTION", &"PLAYER_BULLET", &"LASER",
	&"MISSILE", &"ENEMY", &"ENEMY_ALT", &"ENEMY_BULLET", &"ENEMY_BULLET_ALT",
	&"BOSS", &"CORE", &"CAPSULE", &"SHIELD", &"GOLD", &"DANGER", &"TEXT",
	&"TEXT_DIM",
]


func before_each() -> void:
	Palette.apply(null)


func after_each() -> void:
	Palette.apply(null)


func _colours() -> Array[Color]:
	var out: Array[Color] = [
		Palette.BG, Palette.PLAYER, Palette.PLAYER_ACCENT, Palette.OPTION,
		Palette.PLAYER_BULLET, Palette.LASER, Palette.MISSILE, Palette.ENEMY,
		Palette.ENEMY_ALT, Palette.ENEMY_BULLET, Palette.ENEMY_BULLET_ALT,
		Palette.BOSS, Palette.CORE, Palette.CAPSULE, Palette.SHIELD, Palette.GOLD,
		Palette.DANGER, Palette.TEXT, Palette.TEXT_DIM,
	]
	return out


func test_palette_defaults_match_level_palette() -> void:
	Palette.apply(null)
	var d := LevelPalette.new()
	assert_eq(Palette.BG, d.bg)
	assert_eq(Palette.PLAYER, d.player)
	assert_eq(Palette.PLAYER_ACCENT, d.player_accent)
	assert_eq(Palette.OPTION, d.option)
	assert_eq(Palette.PLAYER_BULLET, d.player_bullet)
	assert_eq(Palette.LASER, d.laser)
	assert_eq(Palette.MISSILE, d.missile)
	assert_eq(Palette.ENEMY, d.enemy)
	assert_eq(Palette.ENEMY_ALT, d.enemy_alt)
	assert_eq(Palette.ENEMY_BULLET, d.enemy_bullet)
	assert_eq(Palette.ENEMY_BULLET_ALT, d.enemy_bullet_alt)
	assert_eq(Palette.BOSS, d.boss)
	assert_eq(Palette.CORE, d.core)
	assert_eq(Palette.CAPSULE, d.capsule)
	assert_eq(Palette.SHIELD, d.shield)
	assert_eq(Palette.GOLD, d.gold)
	assert_eq(Palette.DANGER, d.danger)
	assert_eq(Palette.TEXT, d.text)
	assert_eq(Palette.TEXT_DIM, d.text_dim)


func test_palette_named_colours_are_opaque() -> void:
	Palette.apply(null)
	var colours := _colours()
	assert_eq(colours.size(), ROLE_NAMES.size())
	for i in colours.size():
		assert_eq(colours[i].a, 1.0, "%s is opaque" % ROLE_NAMES[i])


func test_palette_named_roles_are_distinct() -> void:
	Palette.apply(null)
	var colours := _colours()
	for i in colours.size():
		for j in range(i + 1, colours.size()):
			assert_ne(colours[i], colours[j], "%s and %s read as different colours" % [ROLE_NAMES[i], ROLE_NAMES[j]])


func test_palette_apply_maps_a_custom_palette() -> void:
	var p := LevelPalette.new()
	p.bg = Color(0.1, 0.2, 0.3)
	p.player = Color(0.11, 0.22, 0.33)
	p.enemy = Color(0.44, 0.55, 0.66)
	p.text_dim = Color(0.7, 0.8, 0.9)
	Palette.apply(p)
	assert_eq(Palette.active, p)
	assert_eq(Palette.BG, p.bg)
	assert_eq(Palette.PLAYER, p.player)
	assert_eq(Palette.ENEMY, p.enemy)
	assert_eq(Palette.TEXT_DIM, p.text_dim)


func test_palette_apply_null_restores_defaults() -> void:
	var p := LevelPalette.new()
	p.player = Color(0.0, 0.0, 0.0)
	Palette.apply(p)
	assert_eq(Palette.PLAYER, Color(0.0, 0.0, 0.0))
	Palette.apply(null)
	var d := LevelPalette.new()
	assert_eq(Palette.PLAYER, d.player)
	assert_eq(Palette.active.id, d.id)


func test_palette_glow_scales_rgb_and_keeps_alpha() -> void:
	var c := Color(0.25, 0.5, 0.75, 0.4)
	var g := Palette.glow(c, 2.0)
	assert_almost_eq(g.r, 0.5, 0.0001)
	assert_almost_eq(g.g, 1.0, 0.0001)
	assert_almost_eq(g.b, 1.5, 0.0001)
	assert_eq(g.a, c.a)
