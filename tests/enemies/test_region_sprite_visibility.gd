extends GutTest
## Every enemy a region spawns draws a real, opaque frame. A frame count
## copied from another art set must not slice a single sprite into a sliver.

const OPAQUE_MIN := 0.08


func test_every_region_enemy_has_a_visible_texture() -> void:
	for level in LevelLibrary.all():
		LevelLibrary.activate(level)
		var seen: Dictionary = {}
		for def in _enemies(level):
			if seen.has(def.id):
				continue
			seen[def.id] = true
			var built := _built_sprite(def)
			_assert_visible(level, def.id, def.sprite_key, built)
			if built != null and built.get_parent() != null:
				built.get_parent().free()
		for boss in _bosses(level):
			var body := BossFactory.build(boss)
			add_child(body)
			_assert_visible(level, boss.id, boss.sprite_key, _find_sprite(body, "Hull"))
			if boss.core_sprite_key != "":
				_assert_visible(level, boss.id, boss.core_sprite_key, _find_sprite(body, "Core"))
			body.free()


func _enemies(level: LevelDef) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	var stage := level.stage
	if stage == null:
		return out
	for wave in stage.waves:
		if wave != null and wave.enemy != null:
			out.append(wave.enemy)
	return out


func _bosses(level: LevelDef) -> Array[BossDef]:
	var out: Array[BossDef] = []
	var stage := level.stage
	if stage == null:
		return out
	if stage.mid_boss != null:
		out.append(stage.mid_boss)
	if stage.boss != null:
		out.append(stage.boss)
	for extra in stage.extra_mid_bosses:
		if extra != null:
			out.append(extra)
	return out


func _built_sprite(def: EnemyDef) -> SkinnedSprite:
	var entity := EnemyFactory.build(def, Vector2(400, 300))
	add_child(entity)
	var sprite := entity.get_component(SkinnedSprite) as SkinnedSprite
	if sprite == null:
		sprite = _find_sprite(entity, "")
	return sprite


func _find_sprite(node: Node, wanted_name: String) -> SkinnedSprite:
	if node is SkinnedSprite and (wanted_name == "" or node.name == wanted_name):
		return node
	for child in node.get_children():
		var found := _find_sprite(child, wanted_name)
		if found != null:
			return found
	return null


func _assert_visible(level: LevelDef, id: StringName, key: String, sprite: SkinnedSprite) -> void:
	var label := "%s %s key %s" % [level.id, id, key]
	assert_not_null(sprite, "%s has a sprite" % label)
	if sprite == null:
		return
	assert_true(sprite.visible, "%s is visible" % label)
	assert_gt(sprite.modulate.a, 0.5, "%s modulate is opaque" % label)
	assert_gt(sprite.tint.a, 0.5, "%s tint is opaque" % label)
	assert_true(sprite.has_texture(), "%s resolved a texture" % label)
	var entry := sprite.entry()
	var frames := int(entry.get("frames", 1))
	var image := _image_of(entry.get("texture"))
	assert_not_null(image, "%s texture has pixels" % label)
	if image == null:
		return
	assert_gt(image.get_width(), 0, "%s texture width" % label)
	assert_gt(image.get_height(), 0, "%s texture height" % label)
	assert_eq(image.get_width() % maxi(frames, 1), 0, "%s frame count divides the strip" % label)
	var opaque := _opaque(image, frames)
	assert_gt(opaque, OPAQUE_MIN, "%s frame is opaque (%.3f) path %s" % [label, opaque, entry.get("path", "")])


func _image_of(tex: Variant) -> Image:
	if tex == null or not (tex is Texture2D):
		return null
	var texture := tex as Texture2D
	if texture is CanvasTexture:
		var diffuse := (texture as CanvasTexture).diffuse_texture
		if diffuse == null:
			return null
		return diffuse.get_image()
	return texture.get_image()


func _opaque(image: Image, frames: int) -> float:
	var fw := maxi(1, image.get_width() / maxi(frames, 1))
	var step := 2 if fw * image.get_height() < 20000 else 4
	var opaque := 0
	var total := 0
	for y in range(0, image.get_height(), step):
		for x in range(0, fw, step):
			total += 1
			if image.get_pixel(x, y).a > 0.15:
				opaque += 1
	if total == 0:
		return 0.0
	return float(opaque) / float(total)
