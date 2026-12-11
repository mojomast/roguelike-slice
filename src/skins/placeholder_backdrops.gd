class_name PlaceholderBackdrops
extends RefCounted
## Generates horizontally seamless placeholder layers for bg_layer_0..3 at
## half resolution (640x360); the backdrop scales them to fill the screen.
## Deterministic for a given seed so screenshots stay comparable.

const W := 640
const H := 360

static var _cache: Dictionary = {}


static func texture(key: String, seed_value: int = 1) -> Texture2D:
	var cache_key := "%s:%d" % [key, seed_value]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var img: Image
	match key:
		"bg_layer_0":
			img = _space(seed_value)
		"bg_layer_1":
			img = _nebula(seed_value)
		"bg_layer_2":
			img = _ridges(seed_value)
		"bg_layer_3":
			img = _girders(seed_value)
		_:
			img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	_cache[cache_key] = tex
	return tex


static func _space(seed_value: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var k := float(y) / H
		img.fill_rect(Rect2i(0, y, W, 1), Color(0.015, 0.02 + 0.03 * k, 0.06 + 0.05 * k))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 520:
		var p := Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1))
		var b := rng.randf_range(0.25, 1.0)
		var tint := Color(b, b, minf(1.0, b * 1.15))
		img.set_pixelv(p, tint)
		if b > 0.92:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q := Vector2i(posmod(p.x + d.x, W), clampi(p.y + d.y, 0, H - 1))
				img.set_pixelv(q, tint * 0.5)
	return img


static func _nebula(seed_value: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var small := noise.get_seamless_image(W / 2, H / 2, false, false, 0.1, true)
	var img := Image.create(W / 2, H / 2, false, Image.FORMAT_RGBA8)
	var a := Color(0.45, 0.15, 0.65)
	var b := Color(0.1, 0.45, 0.75)
	for y in H / 2:
		var band := 1.0 - absf(float(y) / (H / 2) - 0.5) * 1.4
		for x in W / 2:
			var v := small.get_pixel(x, y).r
			var dens := clampf((v - 0.45) * 2.2, 0.0, 1.0) * band
			var c := a.lerp(b, clampf(v * 1.4 - 0.3, 0.0, 1.0))
			c.a = dens * 0.55
			img.set_pixel(x, y, c)
	img.resize(W, H, Image.INTERPOLATE_BILINEAR)
	return img


static func _ridges(seed_value: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phases: Array[float] = [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var col := Color(0.06, 0.07, 0.16)
	var rim := Color(0.25, 0.35, 0.7, 1.0)
	for x in W:
		var u := TAU * x / W
		var height := 70.0 + 26.0 * sin(u * 2.0 + phases[0]) + 14.0 * sin(u * 5.0 + phases[1]) \
			+ 6.0 * sin(u * 13.0 + phases[2])
		var top := int(H - height)
		img.fill_rect(Rect2i(x, top, 1, H - top), col)
		img.set_pixel(x, top, rim)
	var towers := 18
	for i in towers:
		var x := int(float(i) / towers * W) + rng.randi_range(0, 20)
		var w := rng.randi_range(6, 14)
		var tall := rng.randi_range(30, 90)
		img.fill_rect(Rect2i(posmod(x, W - w), H - 60 - tall, w, tall + 60), col.lightened(0.05))
		for wy in range(H - 55 - tall, H - 50, 9):
			if rng.randf() < 0.5:
				img.fill_rect(Rect2i(posmod(x, W - w) + 2, wy, 2, 2), Color(1.0, 0.75, 0.35))
	return img


static func _girders(seed_value: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 7
	var dark := Color(0.02, 0.025, 0.05, 1.0)
	var light := Color(1.0, 0.35, 0.25, 1.0)
	var segment := 80
	for s in W / segment:
		var x0 := s * segment
		var top := rng.randi_range(8, 26)
		var bottom := rng.randi_range(8, 22)
		img.fill_rect(Rect2i(x0, 0, segment, top), dark)
		img.fill_rect(Rect2i(x0, H - bottom, segment, bottom), dark)
		img.fill_rect(Rect2i(x0 + segment / 2 - 3, top, 6, 6), dark)
		img.fill_rect(Rect2i(x0 + segment / 2 - 1, top + 2, 2, 2), light)
		img.fill_rect(Rect2i(x0, H - bottom, segment, 1), Color(0.2, 0.25, 0.45, 1.0))
	return img
