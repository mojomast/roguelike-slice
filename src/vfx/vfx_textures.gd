class_name VfxTextures
extends RefCounted
## Small procedural textures shared by particle and light blocks, generated
## once and cached: "soft" (round falloff), "spark" (streak), "smoke"
## (lumpy puff), "ring" and "white" (1x1, for shader quads and Line2D UVs).

static var _cache: Dictionary = {}


static func get_texture(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var tex: Texture2D
	match name:
		"spark":
			tex = _radial(64, 16, 2.2)
		"smoke":
			tex = _smoke(64)
		"ring":
			tex = _ring(64)
		"white":
			var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
			tex = ImageTexture.create_from_image(img)
		_:
			tex = _radial(64, 64, 1.6)
	_cache[name] = tex
	return tex


static func _radial(w: int, h: int, power: float) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c := Vector2(w, h) * 0.5
	for y in h:
		for x in w:
			var d := ((Vector2(x, y) + Vector2(0.5, 0.5) - c) / c).length()
			var a := pow(clampf(1.0 - d, 0.0, 1.0), power)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _ring(size: int) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := ((Vector2(x, y) - c) / c).length()
			var a := clampf(1.0 - absf(d - 0.8) * 8.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _smoke(size: int) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.08
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := ((Vector2(x, y) - c) / c).length()
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf(1.0 - d * (1.1 - n * 0.5), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)
